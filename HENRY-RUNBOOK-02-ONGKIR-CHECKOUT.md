# Runbook 02 — Login → Cek Ongkir → Checkout → Midtrans (E2E)

Dari: Hann (backend) · Untuk: Henry (owner Supabase + Midtrans)
Tanggal: 2026-12-22 · Prasyarat: Runbook 01 (CRUD Barang) sudah dijalankan atau minimal dibaca.

Hann tidak bisa mengakses Supabase/Midtrans. Semua langkah remote dijalankan
Henry, berurutan. Kirim balik hanya bagian **"Yang dikirim ke Hann"**.
Jangan kirim key, token, password, atau baris data user.

---

## 1. Ringkasan hasil uji lokal Hann

Seluruh alur backend sudah dijalankan secara lokal dengan **kode Edge Function asli**
dan **migration 001–024 asli** + seed katalog demo (Postgres lokal/PGlite).
RajaOngkir dan Midtrans diganti tiruan yang memakai format respons asli.
Hasil: **29/29 lulus** saat runbook ini ditulis; setelah runbook 03 menjadi 34/34 (`cd supabase/tests; npm install; npm test`).

| # | Skenario | Hasil |
|---|---|---|
| 1 | Registrasi → profil `user` dibuat server, user tidak bisa menaikkan role | PASS |
| 2 | Katalog publik, alamat dan cart lewat jalur RLS yang dipakai Flutter | PASS |
| 3 | Cek ongkir (discover kurir) dengan berat yang dihitung server | PASS |
| 4 | Quote: total dihitung server; field `total` dari client ditolak; alamat user lain ditolak | PASS |
| 5 | Commit checkout: order pending, invoice, reservasi stok; replay idempotent | PASS |
| 6 | Snap: nominal = total server, panggilan kedua memakai token yang sama | PASS |
| 7 | Webhook: signature palsu ditolak; settlement → paid, stok berkurang sekali, cart dibersihkan | PASS |
| 8 | Riwayat + invoice `paid`; user lain tidak melihat apa pun | PASS |
| 9 | Status `expire` → order cancelled, reservasi dilepas, idempotent | PASS |
| 10 | VA pending → kartu deny → settlement pada order yang sama → paid | PASS **setelah fix 024** |
| 11 | Request tanpa login / nominal salah ditolak | PASS |
| 12 | Quote memparse respons **asli** RajaOngkir (Kelapa Gading → Dago, JNE) | PASS |

Uji live yang bisa dilakukan Hann tanpa Supabase: API key RajaOngkir di
`proxy/.env` **valid**. Pencarian lokasi dan hitung ongkir JNE (Kelapa Gading
Barat → Dago, 1.060 g) berhasil: REG Rp12.000, YES Rp24.000.

### Bug yang ditemukan dan diperbaiki: migration 024

`apply_verified_payment_v2` (migration 021) menyimpan `transaction_id` dari
percobaan bayar yang **gagal/pending** ke sesi pembayaran. Midtrans memberi
`transaction_id` baru untuk setiap percobaan di Snap (ganti kartu/ganti metode),
sehingga settlement berikutnya dianggap tidak cocok (`review_required`) dan
**order yang sudah dibayar tetap `pending`**. Ini persis skenario "deny lalu
settlement" di handoff. Fix: `supabase/migrations/20261222002400_e3_retry_attempt_transaction_fix.sql`.
Isi fungsinya identik dengan 021 kecuali satu baris itu, ditambah satu UPDATE
yang membuka kunci sesi pending yang sudah terlanjur terkunci. Tes 10 gagal
tanpa file ini dan lulus dengannya.

---

## 2. Langkah eksekusi (Henry)

### Langkah 1 — Cek status migration di remote (read-only)
SQL Editor:
```sql
select
  to_regclass('public.e3_payment_sessions') is not null                       as m016_e3_tables,
  to_regclass('public.e3_payment_events_order_idx') is not null               as m021_applied,
  pg_get_functiondef('public.claim_payment_session(uuid,uuid)'::regprocedure)
    like '%retryable failed attempt%'                                         as m022_applied,
  pg_get_functiondef('public.apply_verified_payment_v2(uuid,text,text,text,bigint,text,text,text,boolean)'::regprocedure)
    like '%Do NOT pin provider_transaction_id%'                                as m024_applied,
  to_regclass('public.admin_product_audit') is not null                       as m023_applied,
  (select count(*) from public.products where is_active)                      as active_products,
  (select count(*) from public.stores where is_active)                        as active_stores;
```
Harapan sebelum langkah 2: `m016`=true, `active_products` ≥ 30.
Kalau `m021_applied` atau `m022_applied` false, terapkan dulu file 021 lalu 022
(isi file ke SQL Editor, berurutan), baru lanjut.

### Langkah 2 — Terapkan migration 024 (perlu persetujuanmu)
SQL Editor → tempel isi `supabase/migrations/20261222002400_e3_retry_attempt_transaction_fix.sql` → Run, lalu:
```sql
notify pgrst, 'reload schema';
```
Jalankan lagi query Langkah 1 → `m024_applied` harus true.

### Langkah 3 — Aktifkan satu store demo
Checkout ditolak (`STORE_UNAVAILABLE`) selama belum ada store aktif. ID RajaOngkir
`17641` = KELAPA GADING BARAT, KELAPA GADING, JAKARTA UTARA (dicek Hann langsung
ke API RajaOngkir pada 2026-12-22).
```sql
update public.stores
set is_active = true,
    rajaongkir_location_id = 17641,
    address_line = 'Jl. Boulevard Raya, Kelapa Gading (alamat demo)',
    latitude = -6.158800, longitude = 106.905700,
    packing_weight_grams = 100
where code = 'ONG-NORTH' and is_demo = true
returning code, is_active, rajaongkir_location_id;
```
Harapan: 1 baris, `is_active = true`.

### Langkah 4 — Secrets Edge Function
Dashboard → Edge Functions → Secrets (lebih aman daripada CLI karena tidak masuk riwayat shell):

| Nama | Nilai |
|---|---|
| `RAJAONGKIR_API_KEY` | Shipping Cost API key (sama dengan `proxy/.env`) |
| `MIDTRANS_SERVER_KEY` | Server key **Sandbox** (`SB-Mid-server-...`) |
| `MIDTRANS_ENVIRONMENT` | `sandbox` |
| `ONGKIRIN_APP_ORIGIN` | `http://localhost:51987` (origin web demo, persis) |

`SUPABASE_URL` dan `SUPABASE_SERVICE_ROLE_KEY` sudah disediakan runtime.

### Langkah 5 — Deploy function v2 (perlu persetujuanmu)
```powershell
npx --yes supabase@latest functions deploy create-checkout-quote-v2 --project-ref ayqkjvvlsyblpekmencd
npx --yes supabase@latest functions deploy commit-checkout-v2 --project-ref ayqkjvvlsyblpekmencd
npx --yes supabase@latest functions deploy create-payment-v2 --project-ref ayqkjvvlsyblpekmencd
npx --yes supabase@latest functions deploy refresh-payment-status-v2 --project-ref ayqkjvvlsyblpekmencd
npx --yes supabase@latest functions deploy midtrans-webhook-v2 --project-ref ayqkjvvlsyblpekmencd --no-verify-jwt
```
Hanya `midtrans-webhook-v2` yang memakai `--no-verify-jwt` (dipanggil Midtrans, verifikasi lewat signature).
Ini juga men-deploy patch callback `4076396` yang tertunda (P0 di handoff).
Kalau `npx` gagal resolve `registry.npmjs.org`, ganti jaringan (hotspot) lalu ulangi.

### Langkah 6 — Notification URL Midtrans Sandbox
Midtrans Dashboard (mode **Sandbox**) → Settings → Payment → Notification URL:
```
https://ayqkjvvlsyblpekmencd.supabase.co/functions/v1/midtrans-webhook-v2
```
(Bukan `midtrans-webhook` lama.) Klik "Test notification URL" kalau tersedia. Respons
404 `ORDER_NOT_FOUND` untuk notifikasi tes itu normal karena order tesnya tidak ada.

### Langkah 7 — Smoke test E2E remote
Pakai akun **pembeli demo** (bukan admin). Kalau belum ada, daftar lewat aplikasi lalu
konfirmasi email.
```powershell
powershell -ExecutionPolicy Bypass -File supabase/verification/checkout_e2e_smoke.ps1
```
Skrip akan:
1. login,
2. cek produk demo dan store aktif,
3. memakai alamat yang punya ID RajaOngkir atau membuat alamat demo (Dago, Bandung, id 4917),
4. menambah 1 lakban ke cart,
5. cek ongkir,
6. membuat quote,
7. checkout,
8. membuat Snap.

Setelah itu skrip mencetak URL Snap. Buka URL itu, bayar dengan kartu simulator
`4811 1111 1111 1114`, exp `12/30`, CVV `123`, OTP `112233`, lalu tekan Enter.
Skrip kemudian mengecek status, riwayat, dan invoice. Harapan: semua `PASS`.

### Langkah 8 — Bukti webhook (read-only)
```sql
select e.observed_status, e.result, e.received_at
from public.e3_payment_events e
join public.orders o on o.id = e.order_id
where o.created_at > now() - interval '1 hour'
order by e.received_at;
```
Harapan: ada baris `settlement` dengan `result = applied` (dari webhook atau refresh;
yang datang kedua tercatat `duplicate` atau tidak muncul). Jangan kirim `order_id`.

### Langkah 9 (opsional, regresi deny → settlement)
Ulangi Langkah 7. Di halaman Snap, bayar dulu dengan kartu ditolak
`4911 1111 1111 1113` (OTP `112233`). Setelah ditolak, bayar lagi dengan kartu
sukses di halaman yang sama. Harapan: smoke tetap `PASS` 9b (paid).

---

## 3. Yang dikirim ke Hann

1. Hasil query Langkah 1, sebelum dan sesudah Langkah 2 (hanya boolean dan angka).
2. Baris `returning` Langkah 3.
3. **Nama** secret yang sudah ada (tanpa nilai).
4. Baris terakhir dari tiap deploy Langkah 5.
5. Blok `RINGKASAN` Langkah 7 (dan Langkah 9 kalau dijalankan).
6. Hasil Langkah 8 (status, result, waktu).
7. Kalau ada FAIL: `code`/`message` error dari ringkasan dan log function terkait
   (Dashboard → Edge Functions → Logs), tanpa body request.

---

## 4. Catatan untuk frontend (Henry)

- Alamat **wajib** punya `rajaongkir_location_id` (pakai pencarian lokasi RajaOngkir
  yang sudah ada). Tanpa itu quote ditolak `ADDRESS_REGION_UNVERIFIED`.
- Urutan panggilan checkout: `create-checkout-quote-v2` (`discover_only: true`) →
  pilih layanan → `create-checkout-quote-v2` (dengan `courier_service`) → tampilkan
  `subtotal`/`shipping_cost`/`total` dari response (jangan hitung di client) →
  `commit-checkout-v2` (simpan `idempotency_key` UUID per percobaan; kirim ulang
  key yang sama kalau jaringan putus) → `create-payment-v2` → buka `redirect_url`.
- Quote berlaku 5 menit. Kalau commit ditolak karena kedaluwarsa, buat quote baru.
- Sekembalinya dari Snap (callback ke `ONGKIRIN_APP_ORIGIN`), panggil
  `refresh-payment-status-v2` lalu muat ulang detail order.
- `create-payment-v2` bisa membalas `202` dengan `state: creating/unknown`. Tampilkan
  "sedang menyiapkan pembayaran" lalu coba lagi beberapa detik kemudian.

---

## 5. Prompt siap tempel (untuk asisten AI Henry)

> Saya Henry, owner Supabase `ayqkjvvlsyblpekmencd` dan akun Midtrans Sandbox
> repo Ongkirin. Hann (backend) sudah menguji alur login → ongkir → checkout →
> pembayaran secara lokal (29/29 lulus) dan menemukan bug yang diperbaiki di
> migration 024. Ikuti `HENRY-RUNBOOK-02-ONGKIR-CHECKOUT.md` Langkah 1 sampai 8,
> berurutan. Aturan:
> 1. Sebelum langkah yang mengubah remote (2, 3, 4, 5, 6, dan 021/022 kalau
>    perlu), tunjukkan SQL/perintah persisnya dan tunggu persetujuan saya.
> 2. Jangan pernah mencetak, menyimpan, atau menempel nilai key, token, password,
>    atau baris data user. Secret diisi lewat Dashboard oleh saya sendiri.
> 3. Jangan jalankan `supabase db push` dan jangan deploy function legacy
>    (`create-checkout`, `create-payment`, `midtrans-webhook`).
> 4. Kalau hasil langkah tidak sesuai "Harapan", berhenti dan jelaskan
>    kemungkinan penyebabnya sebelum mencoba memperbaiki.
> 5. Di akhir, susun "Yang dikirim ke Hann" (bagian 3) dalam satu blok teks.
>
> Setelah backend lolos, cek layar checkout Flutter terhadap bagian 4 runbook
> (alamat wajib punya RajaOngkir id, total dari server, idempotency key, refresh
> status setelah kembali dari Snap, penanganan 202) dan perbaiki yang belum sesuai.
