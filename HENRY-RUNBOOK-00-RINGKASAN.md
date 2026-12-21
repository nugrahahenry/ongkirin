# Runbook 00 — Ringkasan Semua Runbook Backend (untuk Henry)

Dari: Hann (backend) · Untuk: Henry (pemilik akses Supabase & Midtrans Sandbox)
Project Supabase: `ayqkjvvlsyblpekmencd` · Midtrans: **Sandbox saja**

File ini adalah peta untuk runbook 01–05. Detail langkah, SQL, dan kontrak API ada di masing-masing runbook. Kerjakan **berurutan 01 → 05** supaya urutan migration di remote sama dengan nomor file.

---

## 1. Status backend

Semua fitur tugas sudah punya backend yang lulus uji lokal (Postgres lokal + kode Edge Function asli):

```powershell
cd supabase/tests
npm install
npm test
```
Hasil yang diharapkan: `# pass 44`, `# fail 0`. Tes kontrak lama juga harus tetap lulus: `node --test test/*.mjs` → 10/10.

| Fitur tugas | Runbook | Status lokal | Remote |
|---|---|---|---|
| Registrasi & Login (REST API) | 05 | 6 tes pass | belum |
| CRUD Barang (REST API) | 01 | 17 tes pass | belum |
| Ongkos kirim (RajaOngkir) + checkout | 02 | 12 tes pass + cek live RajaOngkir | belum |
| Payment (Midtrans) + Invoice | 03 | 5 tes pass | belum |
| Riwayat pembelian | 04 | 4 tes pass | belum |

"Remote" berarti belum diterapkan atau dites di Supabase dan Midtrans asli. Itu bagian Henry.

---

## 2. Aturan untuk semua runbook
- Jangan tempel key, token, password, email, atau data user ke chat, file, atau commit. Secret hanya diisi di Dashboard (Supabase → Edge Functions → Secrets).
- **Jangan** pakai `supabase db push`. Migration dijalankan satu per satu lewat SQL Editor, lalu `notify pgrst, 'reload schema';`.
- Service-role key **tidak boleh** ada di Flutter atau APK.
- `--no-verify-jwt` **hanya** untuk `midtrans-webhook-v2`.
- Jangan deploy function legacy (tanpa akhiran `-v2`, kecuali `admin-products` dan `admin-orders`).
- `proxy/.env` berisi key asli: jangan dibagikan atau di-commit (sudah masuk `.gitignore`).
- Langkah read-only boleh langsung dijalankan. Langkah yang mengubah remote perlu persetujuanmu sebagai owner.

---

## 3. Yang perlu disiapkan sekali
1. **Supabase CLI via npx** (tidak perlu install global): `npx --yes supabase@latest login`.
2. **Akun demo buyer** (email + password) untuk smoke test. Jangan pakai akun admin.
3. **Akun admin**: profil di-promote lewat UUID (runbook 01 langkah 3) dan email harus terkonfirmasi.
4. **Publishable key** (`sb_publishable_...`) dari Dashboard → Settings → API. Smoke test memintanya lewat prompt.
5. **Midtrans Sandbox**: server key (`SB-Mid-server-...`) dan akses Dashboard Sandbox.
6. **RajaOngkir API key** (yang sama dengan di `proxy/.env`).

---

## 4. Urutan eksekusi

### Runbook 01 — CRUD Barang · `HENRY-RUNBOOK-01-CRUD-BARANG.md`
- **Masalah:** tidak ada jalur tulis produk sama sekali (E2 sengaja mencabutnya), dan kemungkinan tidak ada admin di remote.
- **Migration:** `20261222002300_admin_product_crud.sql` (9 fungsi `admin_*` + tabel audit).
- **Function:** `admin-products` (pakai JWT).
- **Langkah inti:** cek prasyarat → migration 023 → promote admin via UUID → deploy → `supabase\verification\admin_products_smoke.ps1` (11 cek; produk uji dihapus lagi).

### Runbook 02 — Ongkir & Checkout · `HENRY-RUNBOOK-02-ONGKIR-CHECKOUT.md`
- **Masalah:**
  - Belum ada store aktif, sehingga checkout pasti ditolak.
  - Secret Edge Function masih kosong.
  - Bug: pembayaran ulang setelah gagal (kartu ditolak atau ganti metode) membuat order macet di `pending`.
- **Migration:** `20261222002400_e3_retry_attempt_transaction_fix.sql` (021 dan 022 dulu kalau belum ada).
- **Pengaturan:**
  - Aktifkan store `ONG-NORTH` (RajaOngkir id 17641, Kelapa Gading Barat).
  - Isi 4 secret: `RAJAONGKIR_API_KEY`, `MIDTRANS_SERVER_KEY`, `MIDTRANS_ENVIRONMENT=sandbox`, `ONGKIRIN_APP_ORIGIN`.
  - Ganti Notification URL Midtrans Sandbox ke `.../functions/v1/midtrans-webhook-v2`.
- **Function:** 5 function v2 (lihat bagian 5).
- **Smoke:** `supabase\verification\checkout_e2e_smoke.ps1`. Kartu Sandbox 4811 1111 1111 1114, exp 12/30, CVV 123, OTP 112233.

### Runbook 03 — Payment Midtrans & Invoice · `HENRY-RUNBOOK-03-PAYMENT-INVOICE.md`
- **Masalah:**
  - `payment_expires_at` tidak pernah diisi, jadi order yang ditinggal menahan stok selamanya dan memblokir checkout keranjang berikutnya.
  - Refresh status error 502 selama pembeli belum memilih metode bayar.
  - Metode bayar tidak tercatat, dan belum ada endpoint invoice.
- **Migration:** `20261222002500_e3_payment_expiry_and_invoice.sql`.
  - Batas bayar 24 jam.
  - `expire_unpaid_order_v2` dan sweeper `expire_stale_orders_v2`.
  - `record_payment_method_v2`.
  - RPC invoice `get_my_invoice_v2`.
- **Function:** deploy ulang `create-payment-v2`, `refresh-payment-status-v2`, `midtrans-webhook-v2`.
- **Opsional:** pg_cron `ongkirin-expire-stale-orders` setiap 15 menit.
- **Smoke:** `checkout_e2e_smoke.ps1` (cek baru 8c, 8d, 10e, 10f).

### Runbook 04 — Riwayat Pembelian · `HENRY-RUNBOOK-04-RIWAYAT-PEMBELIAN.md`
- **Masalah:**
  - Order berhenti di `processing` selamanya: tidak ada resi, kirim, konfirmasi diterima, maupun timeline.
  - Tab Dikirim dan Selesai di Flutter selalu kosong.
- **Migration:** `20261222002600_order_fulfillment_history.sql`.
  - Kolom resi dan waktu.
  - `order_status_events` (timeline) dan `admin_order_audit`.
  - `admin_list_orders`, `admin_mark_order_shipped`.
  - `confirm_order_received`.
  - `complete_stale_shipments_v2`.
- **Function:** `admin-orders` (pakai JWT).
- **Opsional:** pg_cron `ongkirin-complete-stale-shipments` setiap jam (selesai otomatis 7 hari setelah dikirim).
- **Smoke:** `checkout_e2e_smoke.ps1` langkah 11 (11a–11g; bagian admin opsional).

### Runbook 05 — Registrasi & Login · `HENRY-RUNBOOK-05-REGISTRASI-LOGIN.md`
- **Masalah:**
  - Nama dan HP profil tidak divalidasi server.
  - Data signup yang aneh bisa menggagalkan registrasi.
  - Akun lama tanpa profil.
  - Nama dari login Google tidak terisi.
- **Migration:** `20261222002700_auth_profile_hardening.sql`.
- **Pengaturan Dashboard Auth:**
  - Confirm email **ON** (disarankan).
  - Password minimal 8.
  - **Site URL** dan **Redirect URLs**, wajib supaya link konfirmasi, reset password, dan login Google kembali ke aplikasi.
- **Smoke:** `supabase\verification\auth_smoke.ps1`: password salah, login, profil, eskalasi role ditolak, validasi, refresh, logout, dan registrasi baru (opsional).

---

## 5. Rangkuman perintah

### Migration (SQL Editor, berurutan, satu per satu)
| Urutan | File | Runbook |
|---|---|---|
| 1 | `20261222002300_admin_product_crud.sql` | 01 |
| 2 | `20261222002400_e3_retry_attempt_transaction_fix.sql` | 02 |
| 3 | `20261222002500_e3_payment_expiry_and_invoice.sql` | 03 |
| 4 | `20261222002600_order_fulfillment_history.sql` | 04 |
| 5 | `20261222002700_auth_profile_hardening.sql` | 05 |

Setelah setiap file: `notify pgrst, 'reload schema';`. Semua file aman dijalankan ulang.

### Deploy Edge Function (versi akhir, cukup sekali setelah semua migration)
```powershell
npx --yes supabase@latest functions deploy admin-products --project-ref ayqkjvvlsyblpekmencd
npx --yes supabase@latest functions deploy admin-orders --project-ref ayqkjvvlsyblpekmencd
npx --yes supabase@latest functions deploy create-checkout-quote-v2 --project-ref ayqkjvvlsyblpekmencd
npx --yes supabase@latest functions deploy commit-checkout-v2 --project-ref ayqkjvvlsyblpekmencd
npx --yes supabase@latest functions deploy create-payment-v2 --project-ref ayqkjvvlsyblpekmencd
npx --yes supabase@latest functions deploy refresh-payment-status-v2 --project-ref ayqkjvvlsyblpekmencd
npx --yes supabase@latest functions deploy midtrans-webhook-v2 --project-ref ayqkjvvlsyblpekmencd --no-verify-jwt
```
Mengerjakan runbook satu per satu juga boleh. Deploy ulang function yang sama tidak masalah.

### Jadwal pg_cron (opsional, aktifkan extension pg_cron dulu)
```sql
select cron.schedule('ongkirin-expire-stale-orders', '*/15 * * * *',
  $$select public.expire_stale_orders_v2(interval '1 hour', 100)$$);
select cron.schedule('ongkirin-complete-stale-shipments', '0 * * * *',
  $$select public.complete_stale_shipments_v2(interval '7 days', 100)$$);
```

### Smoke test remote
```powershell
powershell -ExecutionPolicy Bypass -File supabase\verification\auth_smoke.ps1
powershell -ExecutionPolicy Bypass -File supabase\verification\admin_products_smoke.ps1
powershell -ExecutionPolicy Bypass -File supabase\verification\checkout_e2e_smoke.ps1
```

---

## 6. Checklist cepat
- [ ] `npm test` lokal → 44 pass
- [ ] 01: migration 023 · admin di-promote · deploy `admin-products` · smoke CRUD PASS
- [ ] 02: migration 024 · store ONG-NORTH aktif · 4 secret · deploy 5 function v2 · Notification URL Midtrans · smoke checkout PASS
- [ ] 03: migration 025 · deploy ulang 3 function payment · (cron expire) · cek 8c/8d/10e/10f PASS
- [ ] 04: migration 026 · deploy `admin-orders` · (cron complete) · cek 11a–11g PASS
- [ ] 05: migration 027 · pengaturan Auth (confirm email, password 8, Site/Redirect URL) · smoke auth PASS

---

## 7. Yang dikirim balik ke Hann
Untuk setiap runbook, kirim bagian "Yang dikirim ke Hann" (bagian 3 di tiap file). Isinya hanya teks: hasil query read-only (angka atau boolean), baris "Deployed Function …" atau error, dan semua baris **PASS/FAIL/INFO** dari smoke test. Jangan sertakan key, token, email, atau data pribadi. Nomor invoice cukup dipotong (misalnya `ONG-E3-...123`).

---

## 8. Pekerjaan Flutter (ringkas, detail di bagian 4 tiap runbook)
| Area | Yang perlu dibuat atau diubah |
|---|---|
| Auth (05) | Validasi form (nama 1–100, HP `^\+?[0-9]{8,15}$`, password 8), pesan error GoTrue dan constraint yang ramah |
| Admin produk (01) | Layar CRUD barang memakai `admin-products` |
| Checkout (02) | Alur discover ongkir → quote → commit → create-payment-v2 → buka Snap → refresh |
| Payment & invoice (03) | Hitung mundur `payment_expires_at`, tangani `ORDER_EXPIRED` serta hasil refresh `pending` dan `expired`, layar Invoice dari `get_my_invoice_v2` (+ PDF opsional) |
| Riwayat (04) | Kolom resi dan waktu, paging, timeline `order_status_events`, tombol "Pesanan Diterima", layar admin kelola pesanan (`admin-orders`) |

---

## 9. Prompt siap tempel (untuk asisten AI Henry)
```
Kamu membantu saya (Henry) menjalankan runbook backend Ongkirin di Supabase project ayqkjvvlsyblpekmencd.
Mulai dari HENRY-RUNBOOK-00-RINGKASAN.md, lalu kerjakan HENRY-RUNBOOK-01 sampai 05 berurutan.
Aturan:
- Jangan pernah meminta, menampilkan, atau menyimpan key, token, password, email, atau data user.
- Langkah read-only boleh langsung. Setiap langkah yang mengubah remote (migration, deploy, secrets,
  pengaturan Auth atau Midtrans, cron, update data): jelaskan dampaknya dan tunggu persetujuan saya.
- Jangan gunakan `supabase db push`. `--no-verify-jwt` hanya untuk midtrans-webhook-v2. Midtrans hanya Sandbox.
- Kalau ada langkah yang FAIL, berhenti, jelaskan error-nya, dan siapkan ringkasan untuk Hann sesuai
  bagian "Yang dikirim ke Hann" di runbook terkait.
```
