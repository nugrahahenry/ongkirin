# Runbook 03 — Payment Midtrans (batas waktu bayar) & Invoice

Untuk: Henry (pemilik akses Supabase & Midtrans Sandbox)
Dari: Hann (backend)
Prasyarat: Runbook 02 sudah jalan (migration 024 terpasang, 5 function v2 ter-deploy, secrets terisi).

Aturan tetap sama: jangan tempel key, token, password, atau data user ke chat atau file. Secrets hanya diisi di Supabase Dashboard. Midtrans hanya Sandbox. Jangan pakai `supabase db push`.

---

## 1. Ringkasan dari Hann

### Masalah yang ditemukan di payment
1. **Order yang tidak dibayar menahan stok selamanya.** Kolom `orders.payment_expires_at` ada sejak E3, tetapi tidak pernah diisi. Kalau pembeli membuka Snap lalu menutupnya tanpa memilih metode bayar, Midtrans tidak pernah membuat transaksi. Akibatnya tidak ada webhook, `reserved_stock` tidak pernah dilepas, dan order tetap `pending`.
2. **Satu checkout keranjang yang ditinggal memblokir checkout keranjang berikutnya.** Backend membatasi satu checkout keranjang aktif per user (`E3_ACTIVE_CART_CHECKOUT`). Pembeli yang meninggalkan pembayaran satu kali tidak bisa checkout keranjang lagi.
3. **Refresh status gagal (502) sebelum pembeli memilih metode bayar.** Midtrans menjawab `status_code "404"` ("Transaction doesn't exist."), dan function lama memperlakukannya sebagai error.
4. **Invoice tidak lengkap.** Tabel `invoices` hanya berisi nomor dan status. `payments.payment_type` tidak pernah diisi, jadi metode bayar tidak bisa ditampilkan, dan belum ada endpoint yang mengembalikan isi invoice secara utuh.

### Perbaikan (migration 025 + 3 function)
- `supabase/migrations/20261222002500_e3_payment_expiry_and_invoice.sql`:
  - **Batas waktu bayar 24 jam.** Order v2 baru otomatis mendapat batas 24 jam lewat trigger. Order `pending` lama di-backfill menjadi `created_at + 24 jam`.
  - **`expire_unpaid_order_v2`** (khusus service_role). Membatalkan satu order yang sudah lewat batas dan belum dibayar, lalu melepas reservasi stok dan klaim keranjang. Invoice menjadi `cancelled`, payment menjadi `expired`.
  - **`expire_stale_orders_v2(grace, limit)`** (khusus service_role). Sweeper untuk order yang tidak pernah di-refresh siapa pun. Grace period default 1 jam.
  - **`record_payment_method_v2`** (khusus service_role). Menyimpan `payment_type` dan `payment_bank` (kolom baru) dari notifikasi bayar yang sudah terverifikasi. Hanya event paid pertama yang tercatat; event berikutnya tidak menimpanya.
  - **`get_my_invoice_v2(p_order_id)`** (authenticated). Mengembalikan dokumen invoice lengkap, hanya untuk pemilik order.
- `create-payment-v2`: Snap dibuat dengan `expiry` yang sama dengan `payment_expires_at`, jadi Midtrans menolak pembayaran setelah batas lewat. Kalau batas sudah lewat, function menjawab `409 ORDER_EXPIRED`.
- `refresh-payment-status-v2`: status `404` dari Midtrans dijawab `202 awaiting_payment`, atau `200 expired` kalau batas sudah lewat (stok dilepas). Function ini juga mencatat metode bayar.
- `midtrans-webhook-v2`: mencatat metode bayar (`payment_type`, bank VA, bank kartu, issuer QRIS, atau gerai) setelah settlement/capture.

Kenapa sweeper aman: Snap dikunci dengan expiry yang sama, jadi pembayaran setelah batas ditolak Midtrans. Grace 1 jam menampung notifikasi yang terlambat. Kalau settlement tetap datang setelah order dibatalkan, rekonsiliasi yang sudah ada menandainya `E3_PAID_AFTER_TERMINAL_ORDER` (review manual), bukan hilang diam-diam.

### Hasil uji lokal
`cd supabase/tests && npm install && npm test` → **34/34 pass**. Lima tes baru:

| # | Skenario | Hasil |
|---|---|---|
| 13 | Order baru mendapat batas 24 jam, dan Snap dikirim dengan `expiry` (menit, format `+0700`) | pass |
| 14 | Snap ditinggal tanpa memilih metode → refresh `202 awaiting_payment` → setelah lewat batas `expired`, stok dilepas, invoice `cancelled`, Snap baru ditolak, checkout keranjang bisa lagi | pass |
| 15 | Sweeper hanya membatalkan order yang lewat batas + grace; client tidak bisa memanggil sweeper | pass |
| 16 | Settlement BCA VA mencatat `bank_transfer`/`bca`; notifikasi berikutnya tidak menimpanya | pass |
| 17 | Invoice lengkap untuk pemilik (item, subtotal + ongkir = total, metode bayar). User lain mendapat `INVOICE_NOT_FOUND`, anon ditolak, invoice order batal berstatus `cancelled` | pass |

Tes kontrak lama di repo (`node --test test/*.mjs`) tetap 10/10 pass.

---

## 2. Langkah eksekusi (Henry)

### Langkah 1 — Cek kondisi remote (read-only)
Jalankan di SQL Editor:
```sql
-- 024 harus sudah ada (runbook 02)
select exists (
  select 1 from pg_proc where proname = 'apply_verified_payment_v2'
    and prosrc like '%Do NOT pin provider_transaction_id%'
) as m024_applied;

-- 025 belum ada → false
select exists (select 1 from pg_proc where proname = 'get_my_invoice_v2') as m025_applied;

-- Order pending lama yang akan langsung lewat batas setelah backfill (hanya jumlah)
select count(*) as pending_v2_older_than_24h
from public.orders
where checkout_version = 2 and status = 'pending' and payment_status = 'pending'
  and created_at < now() - interval '24 hours';
```
Catat ketiga angka tersebut. Kalau `m024_applied = false`, kerjakan runbook 02 dulu.

### Langkah 2 — Terapkan migration 025 (perlu persetujuanmu)
Salin seluruh isi `supabase/migrations/20261222002500_e3_payment_expiry_and_invoice.sql` ke SQL Editor, jalankan, lalu jalankan:
```sql
notify pgrst, 'reload schema';
```
Migration ini aman dijalankan ulang (`create or replace`, `add column if not exists`, `drop trigger if exists`).

### Langkah 3 — Verifikasi (read-only)
```sql
select proname from pg_proc
where proname in ('expire_unpaid_order_v2','expire_stale_orders_v2','record_payment_method_v2','get_my_invoice_v2','e3_default_payment_expiry')
order by proname;                                   -- harus 5 baris

select tgname from pg_trigger where tgname = 'orders_e3_default_payment_expiry';  -- 1 baris

select count(*) filter (where payment_expires_at is null) as v2_pending_without_deadline
from public.orders
where checkout_version = 2 and status = 'pending' and payment_status = 'pending';  -- harus 0
```

### Langkah 4 — Deploy ulang 3 function payment (perlu persetujuanmu)
```powershell
npx --yes supabase@latest functions deploy create-payment-v2 --project-ref ayqkjvvlsyblpekmencd
npx --yes supabase@latest functions deploy refresh-payment-status-v2 --project-ref ayqkjvvlsyblpekmencd
npx --yes supabase@latest functions deploy midtrans-webhook-v2 --project-ref ayqkjvvlsyblpekmencd --no-verify-jwt
```
`--no-verify-jwt` hanya untuk webhook, sama seperti runbook 02. Secrets tidak berubah.

### Langkah 5 — Jadwalkan sweeper (opsional tapi disarankan, perlu persetujuanmu)
Tanpa sweeper, order yang ditinggal hanya dibatalkan saat aplikasi memanggil refresh. Dengan sweeper, stok kembali otomatis.
1. Dashboard → Database → Extensions → aktifkan **pg_cron**.
2. Jalankan di SQL Editor:
```sql
select cron.schedule(
  'ongkirin-expire-stale-orders',
  '*/15 * * * *',
  $$select public.expire_stale_orders_v2(interval '1 hour', 100)$$
);
```
3. Cek jadwalnya: `select jobname, schedule from cron.job where jobname = 'ongkirin-expire-stale-orders';`

Kalau ada order lama dari Langkah 1 (`pending_v2_older_than_24h > 0`), sweeper akan membatalkannya pada putaran pertama dan melepas stoknya. Itu memang tujuannya, tetapi pastikan tidak ada order demo yang masih ingin kamu bayar.

Untuk membatalkan jadwal: `select cron.unschedule('ongkirin-expire-stale-orders');`

### Langkah 6 — Smoke test E2E remote
```powershell
powershell -ExecutionPolicy Bypass -File supabase\verification\checkout_e2e_smoke.ps1
```
Alurnya sama seperti runbook 02 (kartu Sandbox 4811 1111 1111 1114, exp 12/30, CVV 123, OTP 112233). Ada 4 cek baru:
- `8c order has payment_expires_at`
- `8d refresh before paying -> 202 awaiting_payment`. Jalankan cek ini **sebelum** membuka URL Snap. Kalau URL sudah dibuka dan metode bayar dipilih, hasilnya bisa 200 `pending` dan cek ini FAIL tanpa ada masalah.
- `10e get_my_invoice_v2 -> paid invoice document`
- `10f payment method recorded` → harus `credit_card` untuk kartu simulator.

### Langkah 7 — Bukti di database (read-only)
```sql
select o.invoice_number, o.status, o.payment_status, o.payment_expires_at,
       p.payment_type, p.payment_bank, i.status as invoice_status
from public.orders o
left join public.payments p on p.order_id = o.id
left join public.invoices i on i.order_id = o.id
where o.checkout_version = 2
order by o.created_at desc
limit 5;
```

### Langkah 8 (opsional) — Uji order ditinggal di remote
1. Checkout satu barang di aplikasi, buka Snap, lalu tutup tanpa memilih metode.
2. Percepat batas waktunya **hanya untuk order uji itu** (perlu persetujuanmu):
```sql
update public.orders set payment_expires_at = now() - interval '1 minute'
where invoice_number = '<INVOICE_ORDER_UJI>' and status = 'pending';
```
3. Tekan "cek status" di aplikasi (atau panggil `refresh-payment-status-v2`). Hasilnya harus `expired`, order `cancelled`, dan stok produk kembali.

---

## 3. Yang dikirim ke Hann
Kirim teks saja, tanpa key, token, atau data pribadi:
1. Hasil Langkah 1 (dua boolean + jumlah order lama).
2. Hasil Langkah 3 (jumlah baris + angka `v2_pending_without_deadline`).
3. Output deploy Langkah 4: cukup baris "Deployed Function ..." atau pesan error.
4. Apakah Langkah 5 dijalankan (ya/tidak).
5. Semua baris PASS/FAIL dari smoke test Langkah 6.
6. Hasil Langkah 7, dengan nomor invoice dipotong (misalnya `ONG-E3-...123`).

---

## 4. Kontrak API untuk frontend (Henry)

### Invoice
`POST {SUPABASE_URL}/rest/v1/rpc/get_my_invoice_v2`
Header: `apikey: <publishable key>`, `Authorization: Bearer <access token user>`, `Content-Type: application/json`
Body: `{"p_order_id": "<uuid order>"}`

Response 200:
```json
{
  "invoice_number": "ONG-E3-...",
  "invoice_status": "paid | unpaid | cancelled",
  "issued_at": "2026-12-21T08:00:00+00:00",
  "paid_at": "2026-12-21T08:05:00+00:00 | null",
  "order": { "id": "...", "status": "processing", "payment_status": "paid", "created_at": "...", "payment_expires_at": "..." },
  "seller": { "store_name": "Ongkirin ..." },
  "buyer": { "name": "...", "phone": "...", "address": "..." },
  "shipping": { "courier_code": "jne", "courier_name": "JNE", "service": "REG", "etd": "1 day",
                "weight_grams": 1060, "product_weight_grams": 960, "packing_weight_grams": 100 },
  "items": [ { "product_name": "...", "sku": "PKG-004", "unit_label": "...", "unit_price": 50000,
               "quantity": 2, "unit_weight_grams": 480, "subtotal": 100000 } ],
  "amounts": { "currency": "IDR", "subtotal": 100000, "shipping_cost": 12000, "total": 112000 },
  "payment": { "provider": "midtrans", "method": "credit_card | bank_transfer | qris | gopay | echannel | cstore | ...",
               "bank": "bca | bni | ... | null", "status": "paid", "paid_at": "...", "transaction_id": "..." }
}
```
- `payment` bisa `null` kalau belum ada percobaan bayar. `method` bisa `null` untuk order yang dibayar sebelum migration 025.
- Semua nominal dalam rupiah (integer), tidak perlu dibagi 100.
- Error: order milik orang lain atau id salah → HTTP 400 dengan `message: "INVOICE_NOT_FOUND"`. Tanpa login → 401.
- Saran tampilan: tombol "Lihat Invoice" di detail pesanan, label status (Lunas, Menunggu Pembayaran, Dibatalkan), dan tombol bagikan/cetak PDF dibuat di Flutter dari JSON ini (misalnya dengan package `pdf` + `printing`).

### Pembayaran
- Tampilkan hitung mundur dari `orders.payment_expires_at`, yang sudah ada di select `fetchOrders`/`fetchOrderDetail`.
- `create-payment-v2` bisa menjawab `409 ORDER_EXPIRED`. Tampilkan "Batas waktu pembayaran habis, silakan checkout ulang."
- Nilai `result` dari `refresh-payment-status-v2` yang perlu ditangani:

| HTTP | `result` | Arti untuk UI |
|---|---|---|
| 200 | `applied` / `already_paid` / `duplicate` | Cek ulang order; kalau `payment_status = paid`, tampilkan lunas |
| 200 | `ignored` + `provider_status: pending` | Menunggu pembayaran (misalnya VA sudah dibuat) |
| 200 | `ignored` + `provider_status: deny/cancel/failure` | Pembayaran gagal, boleh coba bayar lagi di Snap yang sama |
| 202 | `awaiting_payment` | Pembeli belum memilih metode bayar di Snap |
| 200 | `expired` | Batas waktu habis; order dibatalkan, stok kembali |
| 200 | `not_payable` | Order sudah tidak bisa dibayar (sudah dibatalkan) |
| 409 | `review_required` | Butuh pengecekan manual; tampilkan "Pembayaran sedang diverifikasi" |

`PaymentRefreshResult.fromJson` sudah menerima `result` berupa string apa pun, jadi tidak ada perubahan model yang wajib.

---

## 5. Prompt siap tempel (untuk asisten AI Henry)
```
Kamu membantu saya (Henry) menjalankan Runbook 03 Ongkirin di Supabase project ayqkjvvlsyblpekmencd.
Baca HENRY-RUNBOOK-03-PAYMENT-INVOICE.md dan supabase/migrations/20261222002500_e3_payment_expiry_and_invoice.sql.
Aturan:
- Jangan pernah meminta, menampilkan, atau menyimpan key, token, password, atau data user.
- Langkah 1, 3, dan 7 read-only. Langkah 2, 4, 5, dan 8 mengubah remote: tunjukkan dulu apa yang akan dijalankan dan tunggu persetujuan saya.
- Jangan gunakan `supabase db push`. Jangan deploy function legacy (tanpa akhiran -v2).
- `--no-verify-jwt` hanya untuk midtrans-webhook-v2. Midtrans hanya Sandbox.
- Kalau ada langkah yang FAIL, berhenti, jelaskan error-nya, dan siapkan ringkasan untuk Hann sesuai bagian "Yang dikirim ke Hann".
Lalu bantu saya menambahkan layar Invoice di Flutter memakai RPC get_my_invoice_v2 sesuai bagian 4 runbook.
```
