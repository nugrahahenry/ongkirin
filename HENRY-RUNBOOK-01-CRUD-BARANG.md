# Runbook 01 — CRUD Barang (admin-products)

Dari: Hann (backend) · Untuk: Henry (owner Supabase + frontend)
Tanggal: 2026-12-22 · Status: **siap dieksekusi oleh Henry**

Hann tidak punya akses ke Supabase, jadi semua langkah remote di bawah dijalankan
Henry. Tiap langkah punya hasil yang diharapkan. Tolong kirim balik ke Hann hanya
bagian **"Yang dikirim ke Hann"**. Jangan kirim key, token, password, atau baris
data user.

---

## 1. Apa yang berubah

| File | Isi |
|---|---|
| `supabase/migrations/20261222002300_admin_product_crud.sql` | Tabel audit `admin_product_audit` + RPC `admin_list_products`, `admin_get_product`, `admin_create_product`, `admin_update_product`, `admin_delete_product`. Hanya `service_role` yang boleh mengeksekusi. Tidak mengubah tabel, policy, atau grant lama. |
| `supabase/functions/admin-products/index.ts` + `handler.mjs` | Edge Function REST untuk CRUD barang. Memverifikasi JWT, lalu RPC mengecek ulang bahwa user adalah admin dengan email terkonfirmasi. |
| `supabase/tests/*` | Tes lokal (PGlite: menjalankan migration 001–023 di Postgres lokal). **17/17 lulus**. |
| `supabase/verification/admin_products_smoke.ps1` | Smoke test remote: create → list → get → update → conflict → archive → hard delete. Produk tes dibersihkan lagi. |

Aturan bisnis yang dijaga server:
- Hapus default = **arsip** (`is_active=false`). Produk hilang dari katalog publik, riwayat order aman.
- Hapus permanen (`?hard=true`) ditolak kalau produk pernah dipesan, sedang direservasi, atau bagian dari bundle.
- Stok tidak bisa diturunkan di bawah `reserved_stock` (barang yang sedang di-checkout).
- Field wajib saat create: `name`, `price`, `stock`, `weight_grams`, `category_id` (berat + kategori dibutuhkan checkout v2 untuk ongkir).
- `expected_updated_at` opsional untuk mencegah dua admin saling menimpa.

---

## 2. Langkah eksekusi (Henry)

### Langkah 0 — Tarik perubahan
Ambil branch/commit dari Hann, lalu dari root repo:
```powershell
cd supabase/tests; npm install; npm test; cd ../..
```
Harapan: `# fail 0` (saat ini `# pass 44`: 17 tes CRUD + 6 tes registrasi/profil + 21 tes E2E checkout, payment, invoice & riwayat).

### Langkah 1 — Prasyarat di database remote (read-only)
Supabase Dashboard → SQL Editor, jalankan:
```sql
select
  to_regclass('public.e3_payment_sessions') is not null as e3_ok,
  to_regclass('public.product_categories')  is not null as e1_ok,
  exists(select 1 from pg_proc where proname = 'claim_payment_session') as rpc_ok,
  to_regclass('public.admin_product_audit') is not null as crud_already_applied;
```
Harapan: `e3_ok`, `e1_ok`, `rpc_ok` = true, `crud_already_applied` = false.
Kalau salah satu dari tiga pertama false, **stop** dan kabari Hann.

### Langkah 2 — Terapkan migration (butuh persetujuan owner = kamu)
SQL Editor → tempel seluruh isi `supabase/migrations/20261222002300_admin_product_crud.sql` → Run.
Lalu:
```sql
notify pgrst, 'reload schema';
```
Jangan pakai `supabase db push` untuk seluruh folder (sesuai aturan E10: hanya file yang disetujui).

Cek:
```sql
select proname from pg_proc where proname like 'admin\_%' order by 1;
```
Harapan: 9 baris (`admin_assert_actor`, `admin_create_product`, `admin_delete_product`,
`admin_get_product`, `admin_list_products`, `admin_product_json`, `admin_slugify`,
`admin_update_product`, `admin_validate_product_fields`).

### Langkah 3 — Pastikan ada akun admin
Migration E2 menurunkan **semua** admin lama menjadi `user`, jadi kemungkinan
sekarang tidak ada admin sama sekali. Promosikan akunmu berdasarkan **UUID**, bukan email:
```sql
-- 3a. lihat UUID akunmu dan pastikan email sudah terkonfirmasi
select id, email_confirmed_at is not null as confirmed
from auth.users where email = '<email-admin-kamu>';

-- 3b. promosikan (ganti dengan UUID dari 3a)
update public.profiles set role = 'admin' where id = '<uuid-dari-3a>';

-- 3c. cek
select role from public.profiles where id = '<uuid-dari-3a>';
```
Harapan: `confirmed = true` dan `role = admin`.

### Langkah 4 — Deploy Edge Function
```powershell
npx --yes supabase@latest functions deploy admin-products --project-ref ayqkjvvlsyblpekmencd
```
**Jangan** pakai `--no-verify-jwt`. Function memakai secret yang sudah ada:
`SUPABASE_SERVICE_ROLE_KEY` (otomatis), `ONGKIRIN_APP_ORIGIN` (untuk CORS Flutter Web).
Kalau `ONGKIRIN_APP_ORIGIN` belum diisi, set ke origin web demo (`http://localhost:51987`).

### Langkah 5 — Smoke test remote
```powershell
powershell -ExecutionPolicy Bypass -File supabase/verification/admin_products_smoke.ps1
```
Skrip menanyakan publishable key, email, dan password admin (tidak dicetak).
Harapan: semua baris `PASS`, 11 cek.

---

## 3. Yang dikirim ke Hann

1. Output Langkah 0 (baris `# pass` / `# fail`).
2. Hasil Langkah 1 (4 boolean).
3. Hasil Langkah 2 cek `pg_proc` (nama fungsi saja).
4. Hasil Langkah 3c (`admin` / `user`) — tanpa UUID/email.
5. Baris terakhir output deploy Langkah 4 (berhasil/gagal).
6. Blok `RINGKASAN` dari Langkah 5.

Kalau ada FAIL, kirim juga `code` error-nya (mis. `ADMIN_FORBIDDEN`) dan log function
dari Dashboard → Edge Functions → admin-products → Logs (tanpa body request).

---

## 4. Kontrak API untuk frontend (Flutter)

Base URL: `${SUPABASE_URL}/functions/v1/admin-products`
Header: `Authorization: Bearer <access_token user admin>`, `apikey: <publishable key>`, `Content-Type: application/json`.

| Aksi | Request | Sukses |
|---|---|---|
| List | `GET ?search=kardus&include_inactive=true&limit=50&offset=0` | `200 { items: Product[], total, limit, offset }` |
| Detail | `GET /{id}` | `200 Product` |
| Tambah | `POST` body `{ name, price, stock, weight_grams, category_id, sku?, slug?, description?, image_url?, unit_label?, length_cm?, width_cm?, height_cm?, is_active?, is_bundle? }` | `201 Product` |
| Ubah | `PATCH /{id}` body: field yang berubah saja + `expected_updated_at?` (isi dengan `updated_at` saat form dibuka) | `200 Product` |
| Arsip | `DELETE /{id}` | `200 { deleted:false, archived:true, product }` |
| Hapus permanen | `DELETE /{id}?hard=true` | `200 { deleted:true, archived:false, id }` |
| Aktifkan lagi | `PATCH /{id}` body `{ "is_active": true }` | `200 Product` |

`Product` = `{ id, sku, name, slug, description, price, stock, reserved_stock, available_stock, image_url, category_id, weight_grams, unit_label, length_cm, width_cm, height_cm, is_bundle, is_demo, is_active, created_at, updated_at }`.
Harga dalam rupiah (integer), berat dalam gram, `image_url` harus `https://`.
Daftar kategori: `GET /rest/v1/product_categories?select=id,name&is_active=eq.true&order=sort_order`.

Error selalu `{ code, message, retryable, field? }`. `message` sudah dalam Bahasa Indonesia dan aman ditampilkan:

| HTTP | code | Saran UI |
|---|---|---|
| 401 | `AUTH_REQUIRED`, `INVALID_AUTH` | arahkan ke login |
| 403 | `ADMIN_FORBIDDEN` | sembunyikan menu admin |
| 404 | `ADMIN_NOT_FOUND` | refresh list |
| 409 | `ADMIN_CONFLICT` | "data sudah berubah", muat ulang form |
| 409 | `ADMIN_DUPLICATE` | tandai field SKU/slug |
| 409 | `ADMIN_STOCK_BELOW_RESERVED` | tampilkan `reserved_stock` sebagai batas bawah |
| 409 | `ADMIN_PRODUCT_IN_USE` | tawarkan Arsip |
| 422 | `ADMIN_MISSING_FIELD`, `ADMIN_INVALID_FIELD` | tandai input sesuai `field` |

Menu admin cukup tampil kalau `profiles.role == 'admin'` (sudah dibaca `fetchProfile`).
Itu hanya kosmetik; keamanan tetap di server.

---

## 5. Prompt siap tempel (untuk Claude Code / AI assistant di laptop Henry)

> Saya Henry, owner project Supabase `ayqkjvvlsyblpekmencd` repo Ongkirin. Hann
> (backend) menyiapkan fitur CRUD Barang dan saya yang mengeksekusi di remote.
> Ikuti `HENRY-RUNBOOK-01-CRUD-BARANG.md` di root repo, langkah 0 sampai 5,
> berurutan. Aturan:
> 1. Sebelum tiap langkah yang mengubah remote (Langkah 2, 3b, 4), tunjukkan
>    perintah/SQL persisnya dan tunggu persetujuan saya.
> 2. Jangan pernah mencetak atau menyimpan key, token, password, atau baris
>    data user. Jangan pakai `--no-verify-jwt` untuk admin-products. Jangan
>    jalankan `supabase db push`.
> 3. Kalau hasil sebuah langkah tidak sesuai "Harapan", berhenti dan jelaskan.
> 4. Di akhir, susun bagian "Yang dikirim ke Hann" (bagian 3 runbook) dalam
>    satu blok teks yang bisa saya salin.
>
> Setelah backend lolos, bantu saya membuat layar admin produk di Flutter sesuai
> kontrak API di bagian 4 runbook: list dengan search + toggle tampilkan arsip,
> form tambah/ubah (dropdown kategori dari `product_categories`, validasi harga,
> stok, berat > 0), tombol Arsip dan Hapus permanen dengan konfirmasi, dan
> penanganan error per `code`. Tambahkan method di `SupabaseRestService`
> mengikuti pola `functionsUri` yang sudah ada. Menu admin hanya muncul untuk
> `profile.isAdmin`.
