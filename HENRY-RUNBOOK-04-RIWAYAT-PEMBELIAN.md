# Runbook 04 — Riwayat Pembelian (pengiriman, konfirmasi diterima, timeline)

Untuk: Henry (pemilik akses Supabase)
Dari: Hann (backend)
Prasyarat: Runbook 01 (admin + `admin_assert_actor` dari migration 023), 02, dan 03 sudah jalan.

Aturan tetap sama: jangan tempel key, token, password, atau data user ke chat atau file. Jangan pakai `supabase db push`.

---

## 1. Ringkasan dari Hann

### Masalah
Riwayat pembelian bisa dibaca (RLS hanya pemilik), tetapi **siklus order berhenti di `processing`**:
- Tidak ada cara untuk mengubah order menjadi `shipped` atau `completed`, dan belum ada kolom nomor resi. Tab "Dikirim" dan "Selesai" di Flutter (`OrderStatusKind.shipped/completed`) tidak akan pernah terisi.
- Pembeli tidak bisa menandai pesanan diterima.
- Tidak ada timeline status (kapan dibuat, dibayar, dikirim, selesai, atau dibatalkan).
- Admin tidak punya daftar pesanan yang harus dikirim. Ini disengaja oleh E2: data transaksi hanya bisa dibaca pemiliknya lewat RLS.

### Perbaikan
`supabase/migrations/20261222002600_order_fulfillment_history.sql`:
- `orders` mendapat kolom `tracking_number` (format `A-Z0-9-`, 4–40 karakter, sama dengan validasi `TrackingRequest` di Flutter), `shipped_at`, `completed_at`, dan `cancelled_at`. Kolom waktu diisi otomatis oleh trigger.
- Tabel **`order_status_events`**: timeline append-only yang diisi trigger setiap kali `status` atau `payment_status` berubah. Semua jalur ikut tercatat: checkout, webhook/refresh Midtrans, expiry, kirim, dan selesai. Isinya bisa dibaca pemilik order saja dan tidak bisa ditulis dari client. Order lama di-backfill dengan dua event (`pending`, lalu status saat ini).
- Tabel **`admin_order_audit`** (khusus service_role): mencatat admin mana yang mengirim order mana. ID admin tidak ikut di timeline pembeli.
- **`admin_list_orders`** dan **`admin_mark_order_shipped`** (khusus service_role, admin terverifikasi). Kirim hanya boleh untuk order `processing`, sudah `paid`, dan tidak sedang `fulfillment_review`. Mengirim ulang dengan resi yang sama aman; resi berbeda ditolak.
- **`confirm_order_received(p_order_id)`** (authenticated, hanya pemilik). Mengubah `shipped` menjadi `completed`.
- **`complete_stale_shipments_v2(after, limit)`** (khusus service_role). Menyelesaikan otomatis order yang sudah dikirim lebih dari 7 hari, untuk pg_cron.

Edge Function baru **`admin-orders`** (memakai JWT, bukan `--no-verify-jwt`):
- `GET /functions/v1/admin-orders?status=processing&limit=50&offset=0` → daftar pesanan untuk dikirim.
- `POST /functions/v1/admin-orders/<order_id>/ship` dengan body `{"tracking_number":"JNE0012345678"}`.

Catatan privasi: daftar admin memuat nama, telepon, dan alamat penerima karena dibutuhkan untuk mengirim paket. Data itu hanya keluar ke admin yang emailnya terverifikasi, lewat function service-role ini. RLS tabel `orders` tetap hanya untuk pemilik.

### Hasil uji lokal
`cd supabase/tests && npm install && npm test` → **38/38 pass**. Empat tes baru:

| # | Skenario | Hasil |
|---|---|---|
| 18 | Timeline order dibayar (`pending → processing/paid`) dan order kedaluwarsa (`pending → cancelled/expired`, `cancelled_at` terisi). User lain tidak melihat apa pun. Client tidak bisa memalsukan event atau mengubah status | pass |
| 19 | Admin melihat daftar pesanan siap kirim (dengan `item_count`). Non-admin 403, tanpa login 401. Resi tidak valid atau field tambahan 422. Kirim → `shipped` (resi di-uppercase), kirim ulang aman, resi lain 409, order batal 409, id tidak ada 404. Audit tercatat | pass |
| 20 | Pembeli lain mendapat `ORDER_NOT_FOUND`; order belum dikirim mendapat `ORDER_NOT_SHIPPED`. Konfirmasi → `completed`, konfirmasi ulang aman. Timeline: `pending(system) → processing(system) → shipped(admin, "resi …") → completed(buyer, "pesanan diterima")` | pass |
| 21 | Pengiriman lebih dari 7 hari selesai otomatis (`actor system`, "otomatis selesai"); pengiriman baru tidak. Client tidak bisa menjalankannya. Riwayat per status hanya milik sendiri | pass |

Tes kontrak lama di repo tetap 10/10 pass.

---

## 2. Langkah eksekusi (Henry)

### Langkah 1 — Cek kondisi remote (read-only)
```sql
select exists (select 1 from pg_proc where proname = 'admin_assert_actor') as m023_applied;   -- harus true
select exists (select 1 from pg_proc where proname = 'get_my_invoice_v2')  as m025_applied;   -- harus true
select exists (select 1 from pg_proc where proname = 'confirm_order_received') as m026_applied; -- false
select status, payment_status, count(*) from public.orders group by 1, 2 order by 1, 2;
select count(*) as admins from public.profiles where role = 'admin';                            -- minimal 1
```
Kalau `m023_applied` atau `m025_applied` bernilai false, kerjakan runbook 01 atau 03 dulu. Kalau `admins = 0`, ulangi runbook 01 langkah 3 (promosikan admin).

### Langkah 2 — Terapkan migration 026 (perlu persetujuanmu)
Salin seluruh isi `supabase/migrations/20261222002600_order_fulfillment_history.sql` ke SQL Editor, jalankan, lalu:
```sql
notify pgrst, 'reload schema';
```
Migration ini aman dijalankan ulang: backfill hanya mengisi order yang belum punya event.

### Langkah 3 — Verifikasi (read-only)
```sql
select proname from pg_proc
where proname in ('admin_list_orders','admin_mark_order_shipped','confirm_order_received',
                  'complete_stale_shipments_v2','log_order_status_event','order_lifecycle_timestamps')
order by proname;                                                          -- 6 baris

select tgname from pg_trigger
where tgname in ('orders_log_status_event','orders_lifecycle_timestamps'); -- 2 baris

select count(*) as orders_without_timeline from public.orders o
where not exists (select 1 from public.order_status_events e where e.order_id = o.id);  -- 0
```

### Langkah 4 — Deploy `admin-orders` (perlu persetujuanmu)
```powershell
npx --yes supabase@latest functions deploy admin-orders --project-ref ayqkjvvlsyblpekmencd
```
Jangan pakai `--no-verify-jwt`. Function ini tidak butuh secret baru.

### Langkah 5 — Jadwalkan selesai-otomatis (opsional, perlu persetujuanmu)
pg_cron sudah diaktifkan di runbook 03 langkah 5. Kalau belum, aktifkan dulu di Dashboard → Database → Extensions.
```sql
select cron.schedule(
  'ongkirin-complete-stale-shipments',
  '0 * * * *',
  $$select public.complete_stale_shipments_v2(interval '7 days', 100)$$
);
```
Untuk membatalkan: `select cron.unschedule('ongkirin-complete-stale-shipments');`

### Langkah 6 — Smoke test remote
```powershell
powershell -ExecutionPolicy Bypass -File supabase\verification\checkout_e2e_smoke.ps1
```
Alurnya sama seperti runbook 02/03 (login buyer, bayar dengan kartu Sandbox). Di akhir ada langkah 11:
- `11a` timeline pending → processing/paid
- `11b` konfirmasi sebelum dikirim ditolak (`ORDER_NOT_SHIPPED`)
- Skrip lalu bertanya **"Uji pengiriman dengan akun ADMIN sekarang? (y/n)"**. Jawab `y`, lalu masukkan email dan password admin (input tersembunyi). Cek yang dijalankan:
  - `11c` admin login
  - `11d` daftar `admin-orders` memuat order ini
  - `11e` kirim dengan resi uji `SMOKExxxxxx` → shipped
  - `11f` buyer konfirmasi → completed
  - `11g` timeline berakhir shipped(admin) → completed(buyer)

Langkah `y` mengubah order uji menjadi `completed` di remote. Itu wajar karena order ini memang order demo dari smoke test.

### Langkah 7 — Bukti (read-only)
```sql
select e.status, e.payment_status, e.actor, e.note, e.created_at
from public.order_status_events e
join public.orders o on o.id = e.order_id
order by o.created_at desc, e.created_at
limit 10;

select action, count(*) from public.admin_order_audit group by action;
```

---

## 3. Yang dikirim ke Hann
Kirim teks saja, tanpa key, token, atau data pribadi:
1. Hasil Langkah 1: tiga boolean, jumlah order per status, dan jumlah admin.
2. Hasil Langkah 3: jumlah baris dan angka `orders_without_timeline`.
3. Output deploy Langkah 4: baris "Deployed Function ..." atau pesan error.
4. Apakah Langkah 5 dijalankan (ya/tidak).
5. Semua baris PASS/FAIL dari smoke test, termasuk 11a–11g.
6. Hasil Langkah 7: kolom `note` boleh disertakan, karena isinya hanya resi uji.

---

## 4. Kontrak API untuk frontend (Henry)

### Daftar riwayat (buyer) — sudah ada, tambahkan kolom baru
`GET /rest/v1/orders?select=...,tracking_number,shipped_at,completed_at,cancelled_at,order_items(count)&order=created_at.desc,id.desc&limit=20&offset=0`
- `order_items(count)` memberi jumlah baris item per order untuk kartu riwayat.
- Gunakan `limit` + `offset` (atau header `Range`) untuk paging. `fetchOrders` saat ini memakai batas tetap 100.
- `fetchOrders` sudah punya fallback ke select lama kalau server menolak kolom (400), jadi menambah kolom aman walau migration 026 belum diterapkan.
- Filter per tab bisa di server: `status=eq.shipped`, `status=in.(pending)`, `status=eq.completed`, `status=eq.cancelled`.

### Timeline (buyer)
`GET /rest/v1/order_status_events?select=status,payment_status,actor,note,created_at&order_id=eq.<uuid>&order=created_at.asc`

Contoh hasil:
```json
[
  {"status":"pending","payment_status":"pending","actor":"system","note":null,"created_at":"..."},
  {"status":"processing","payment_status":"paid","actor":"system","note":null,"created_at":"..."},
  {"status":"shipped","payment_status":"paid","actor":"admin","note":"resi JNE0012345678","created_at":"..."},
  {"status":"completed","payment_status":"paid","actor":"buyer","note":"pesanan diterima","created_at":"..."}
]
```
Saran label: `pending` = Pesanan dibuat, `processing/paid` = Pembayaran diterima, `shipped` = Dikirim (tampilkan resi), `completed` = Selesai, `cancelled/expired` = Dibatalkan (waktu bayar habis), `cancelled/failed` = Dibatalkan (pembayaran gagal).

### Konfirmasi pesanan diterima (buyer)
`POST /rest/v1/rpc/confirm_order_received` dengan body `{"p_order_id":"<uuid>"}`
- 200: `{"order_id":"...","status":"completed","completed_at":"...","replayed":false}`
- 400 `message: "ORDER_NOT_SHIPPED"`: tombol hanya ditampilkan saat `status = shipped`.
- 400 `message: "ORDER_NOT_FOUND"`: bukan order milik user.

Tampilkan tombol "Pesanan Diterima" di detail order saat status `shipped`, dengan dialog konfirmasi. Jelaskan juga bahwa order selesai otomatis 7 hari setelah dikirim.

### Pelacakan resi
`tracking_number` + `courier_code` sudah cukup untuk `TrackingRequest` di `lib/features/tracking/tracking_adapter.dart`. Adapter pelacakan masih `UnavailableTrackingAdapter`. Untuk sekarang, tampilkan resi dengan tombol salin. Integrasi API pelacakan bisa jadi pekerjaan terpisah.

### Admin (layar kelola pesanan)
- `GET /functions/v1/admin-orders?status=processing|shipped|completed|cancelled|pending|all&limit=50&offset=0`
  → `{ items: [{ id, invoice_number, status, payment_status, fulfillment_review, created_at, total, courier_code, courier_name, courier_service, recipient_name, recipient_phone, shipping_address, store_name, weight_grams, tracking_number, shipped_at, item_count }], total, limit, offset }`
- `POST /functions/v1/admin-orders/<id>/ship` dengan body `{"tracking_number":"..."}` → `{ order_id, status: "shipped", tracking_number, shipped_at, replayed }`
- Error: 401 (belum login), 403 `ADMIN_FORBIDDEN`, 404 `ADMIN_ORDER_NOT_FOUND`, 409 `ADMIN_ORDER_NOT_SHIPPABLE`, 422 `ADMIN_INVALID_FIELD` (dengan `field`).

---

## 5. Prompt siap tempel (untuk asisten AI Henry)
```
Kamu membantu saya (Henry) menjalankan Runbook 04 Ongkirin di Supabase project ayqkjvvlsyblpekmencd.
Baca HENRY-RUNBOOK-04-RIWAYAT-PEMBELIAN.md dan supabase/migrations/20261222002600_order_fulfillment_history.sql.
Aturan:
- Jangan pernah meminta, menampilkan, atau menyimpan key, token, password, atau data user.
- Langkah 1, 3, dan 7 read-only. Langkah 2, 4, 5, dan jawaban "y" di smoke test mengubah remote: tunjukkan dulu apa yang akan dijalankan dan tunggu persetujuan saya.
- Jangan gunakan `supabase db push`. Deploy admin-orders TANPA --no-verify-jwt.
- Kalau ada langkah yang FAIL, berhenti, jelaskan error-nya, dan siapkan ringkasan untuk Hann sesuai bagian "Yang dikirim ke Hann".
Lalu bantu saya memperbarui layar riwayat Flutter (kolom baru, paging, timeline, tombol "Pesanan Diterima")
dan layar admin kelola pesanan sesuai bagian 4 runbook.
```
