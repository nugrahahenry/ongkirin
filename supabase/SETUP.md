# Ongkirin Supabase Setup

Dokumen ini menjadi rujukan utama untuk database PostgreSQL Ongkirin di Supabase.

Flow legacy checkout ada di [`BACKEND_FLOW.md`](BACKEND_FLOW.md) sebagai catatan
kontrak lama. Untuk R2 Academic Demo gunakan checkout v2 dan ikuti
[`verification/e10_remote_checkout_approval.md`](verification/e10_remote_checkout_approval.md).

## Project

- Organization: `Eclipse Star`
- Project: `Ongkirin`
- Project URL: `https://ayqkjvvlsyblpekmencd.supabase.co`
- Database engine: PostgreSQL

## Migration history

Jalankan migration satu kali dan simpan file SQL-nya sebagai histori schema.

1. `migrations/20261219000100_ongkirin_ecommerce.sql` membuat tabel, relasi, trigger, index, dan RLS.
2. `migrations/20261219000200_api_grants_patch.sql` memberikan grant Data API untuk role aplikasi dan backend.
3. `migrations/20261219000300_public_api_grants_only.sql` memastikan role `anon` dapat membaca katalog produk dan memuat ulang schema PostgREST.
4. `migrations/20261219000400_finalize_paid_order_rpc.sql` menambahkan RPC untuk finalisasi pembayaran dan pengurangan stok atomik.
5. `migrations/20261219000500_finalize_paid_order_cleanup.sql` menjaga RPC tetap idempoten dan menghapus hanya item keranjang yang sudah dibayar.
6. `migrations/20261219000600_default_address_rpc.sql` menambahkan pergantian alamat utama secara atomik.
7. `migrations/20261219000700_auth_authorization_hardening.sql` memperjelas execute privilege function dan memastikan RLS tetap aktif.
8. `migrations/20261219000800_role_assignments.sql` menetapkan Henry sebagai admin dan Diego sebagai user melalui tabel server-managed.

Migration `20261219000900_e1_catalog.sql` sampai `20261219001300_e1_order_context.sql`
adalah candidate E1 lokal yang menambah metadata katalog, gallery, bundle, store,
favorites, dan snapshot order. Candidate ini sudah diuji pada PostgreSQL disposable,
tetapi belum dianggap terapkan di Supabase linked. Jangan menjalankannya ke remote
sebelum inventory schema, review migration plan, dan approval deployment selesai.

Migration `20261219001400_e2_role_boundaries.sql` dan
`20261219001500_e2_transaction_privacy.sql` adalah candidate E2 lokal. Keduanya
mengetatkan role, profile ownership, transaction reads, dan kolom payment yang
boleh dibaca client. Candidate ini bergantung pada baseline 001–013 dan belum
diterapkan ke Supabase linked. Reconciliation 008, preflight grant, approval
privilege, dan runtime two-account tests wajib selesai sebelum remote use.

Jika E2 berhenti dengan `relation "public.role_assignments" does not exist`,
jalankan `verification/008_role_assignments_reconciliation.sql` lebih dahulu.
File tersebut membuat dependency role secara aman dan membiarkan mapping role
kosong. Jangan menggantinya dengan migration `20261219000800` ketika E2 sedang
dipulihkan karena migration legacy itu langsung memuat mapping email.

Migration `20261219001600_e3_transaction_foundation.sql` dan
`20261219001700_e3_cart_atomic_rpc.sql` adalah candidate E3 lokal. Keduanya
menyiapkan ledger quote, reservation, payment session, event, dan atomic cart
RPC. Candidate ini belum menerapkan checkout v2 atau payment lifecycle. Flag
`ONGKIRIN_E3_TRANSACTIONS_ENABLED` tetap `false` secara default dan hanya boleh
diaktifkan setelah RPC, Edge Function, provider Sandbox, concurrency, dan
reconciliation evidence selesai.

Migration `20261219001800_e3_commit_checkout_v2.sql` menambahkan commit RPC
service-only untuk quote yang sudah dibuat oleh trusted backend. RPC ini
memvalidasi snapshot, mengunci produk, alamat, store, dan cart, lalu membuat
order v2, invoice, shipping snapshot, reservation, cart claim, dan payment
session secara atomik. Quote discovery, network call RajaOngkir, payment claim,
webhook, dan reconciliation belum diaktifkan.

Migration `20261219001900_e3_payment_session_fencing.sql` menambahkan claim,
complete, dan unknown transition yang service-only untuk payment session v2.
Lease yang habis menjadi `unknown`. Candidate follow-up
`20261221002200_e3_payment_session_retry.sql` membuka lease baru untuk retry
selama order masih pending. `create-payment-v2` tetap candidate Sandbox dan
belum dideploy.

Migration `20261219002000_e3_verified_payment_reconciliation.sql` menambahkan
RPC `apply_verified_payment_v2` yang service-only. RPC ini menerima field minimal
dari response Midtrans yang sudah diverifikasi, menyimpan event hash secara
idempotent, mengunci order dan reservation, mengonsumsi inventory secara atomik
untuk settlement atau capture dengan fraud `accept`, dan merilis reservation
hanya bila status terminal nonpayable dikirim dengan flag eksplisit. Mismatch
nominal, currency, environment, transaction ID, atau fraud masuk ke
`fulfillment_review` tanpa membuat pembayaran sukses palsu.
`refresh-payment-status-v2` adalah candidate Sandbox yang mengambil status
Midtrans melalui host status resmi, tidak menyimpan raw payload, lalu memanggil
RPC tersebut. Function ini belum dideploy dan belum melakukan request provider
di environment nyata.
`midtrans-webhook-v2` memakai signature notification Midtrans, menerima order v2
saja, dan mengirim field minimal yang sudah diverifikasi ke RPC yang sama. Legacy
`midtrans-webhook` tetap tidak dipakai untuk order v2.

Candidate `20261221002100_e3_retryable_payment_attempts.sql` mempertahankan
reservation untuk `deny`, `cancel`, dan `failure`, serta hanya menjadikan
`expire` sebagai terminal nonpayable. Candidate `20261221002200` melengkapi
retry session yang sebelumnya berhenti pada state `unknown`.

Flutter memakai `supabase_flutter` sebagai session owner ketika publishable key
tersedia dan memakai REST adapter yang sama untuk model commerce. Auth SDK
dipin ke versi `2.18.5` dengan PKCE. Google OAuth tetap gated sampai callback
provider dan platform target diverifikasi.

Seed `seed/e1_demo_catalog.sql` bersifat opt-in untuk dev atau staging. Verification
read-only E0 dan E1 ada di `verification/e0_remote_inventory.sql` dan
`verification/e1_checks.sql`. Seed tidak boleh dijalankan pada
production atau dipasang sebagai migration otomatis.

Migration kedua dan ketiga sudah digunakan untuk memperbaiki hak akses Data API. Jangan menjalankannya berulang kali kecuali membuat project Supabase baru.

## Tables

- `profiles`
- `products`
- `addresses`
- `cart_items`
- `orders`
- `order_items`
- `shipping_quotes`
- `payments`
- `invoices`
- `role_assignments` (server-managed, tidak dibaca oleh client)

## Access policy

- Katalog `products` dapat dibaca publik.
- Profil, alamat, keranjang, pesanan, pembayaran, dan invoice memerlukan user login.
- Operasi admin dan webhook pembayaran dilakukan melalui backend dengan secret key.
- RLS aktif pada seluruh tabel aplikasi.

Request anonim ke `products` sudah tervalidasi mengembalikan `HTTP 200` dengan 0 baris. Request anonim ke tabel user mengembalikan `401`, yang memang diharapkan sebelum autentikasi.

## Environment variables

Simpan konfigurasi lokal di file `.env` yang diabaikan Git.

```env
SUPABASE_URL=https://ayqkjvvlsyblpekmencd.supabase.co
SUPABASE_PUBLISHABLE_KEY=sb_publishable_...

# Backend only. Jangan masukkan ke Flutter atau APK.
SUPABASE_SECRET_KEY=sb_secret_...
```

Project lama yang belum memakai key baru dapat menggunakan `SUPABASE_SERVICE_ROLE_KEY` di backend. Jangan pernah menaruh secret key di source code, browser, APK, screenshot, README, atau chat.

## Current Flutter data layer

The Flutter client currently includes REST models and service methods for products, profiles, addresses, cart items, and order history. It supports password recovery, password updates, profile reads, and profile updates. Address create, edit, delete, and default-address switching are included in the data layer. Cart and account data require an authenticated session and follow the RLS policies above.

### Google login

Google login memakai Google Cloud untuk OAuth client credentials, lalu Supabase Auth untuk session aplikasi. Role tidak ditentukan dari Flutter. `profiles.role` adalah sumber kebenaran server. Pembuatan akun baru selalu menghasilkan `user`.

#### Konfigurasi satu kali

1. Di Google Cloud Console, pilih atau buat project OAuth untuk Ongkirin.
2. Buka **APIs & Services > OAuth consent screen**. Untuk pengujian, gunakan mode **External** dan tambahkan email Henry serta Diego sebagai test users bila aplikasi masih berstatus testing.
3. Buat **OAuth Client ID** dengan application type **Web application**.
4. Pada **Authorized JavaScript origins**, tambahkan URL yang dipakai untuk membuka Flutter Web, misalnya `http://localhost:8080` dan `http://192.168.1.5:8080`.
5. Pada **Authorized redirect URIs**, tambahkan callback Supabase berikut.

   ```text
   https://ayqkjvvlsyblpekmencd.supabase.co/auth/v1/callback
   ```

6. Di Supabase Dashboard, buka **Authentication > Providers > Google**, aktifkan provider, lalu masukkan Google Client ID dan Client Secret dari langkah sebelumnya.
7. Di **Authentication > URL Configuration**, tambahkan redirect URL aplikasi yang digunakan saat uji, misalnya `http://localhost:8080/**` dan `http://192.168.1.5:8080/**`.

Flutter memakai `SUPABASE_AUTH_REDIRECT_URL` yang sudah disetujui sebagai `redirect_to`, kemudian membaca session dari callback Supabase. Aplikasi tidak mengambil host runtime arbitrer. Google Cloud hanya menerbitkan kredensial OAuth. Supabase tetap menangani session, database, dan RLS. Untuk Android/iOS native, siapkan client ID native dan deep link terpisah sebelum login Google di APK diaktifkan.

#### Role dan akses

| Identitas | Role | Akses awal |
| --- | --- | --- |
| Pengunjung tanpa sesi | `guest` | katalog aktif yang bersifat publik |
| Akun terautentikasi | `user` | katalog, alamat, cart, checkout, dan riwayat milik sendiri |
| UUID operator yang disetujui | `admin` | endpoint admin yang nanti dibuat setelah verifikasi terpisah |

Role diambil dari `profiles.role` dan dijaga oleh RLS. User biasa tidak dapat menaikkan role sendiri. `role_assignments` tidak digunakan sebagai jalur otorisasi client. Reprovision admin harus memakai UUID `auth.users` yang diverifikasi dan persetujuan terpisah.

Checkout uses a `CheckoutDraft` payload containing only the address, route, courier, weight, and product quantities. The client does not send subtotal, shipping cost, or total as trusted values. A backend or Edge Function must reload product prices, validate stock, request the shipping quote, and calculate the final order total.

The initial `create-checkout`, `create-payment`, and `midtrans-webhook`
functions are legacy references. R2 Academic Demo uses the v2 function set
and keeps the legacy flow disabled.

Flutter menyediakan `CheckoutController` untuk memisahkan state pembuatan order dari state Snap token. Screen checkout dapat memilih cara menampilkan `payment.redirectUrl` atau menjalankan Snap.js berdasarkan referensi UI yang disepakati.

## Next integration order

1. Tambahkan client Supabase ke Flutter menggunakan URL dan publishable key.
2. Implementasikan registrasi, login, dan session restore.
3. Sambungkan katalog produk dari `products` ke UI setelah referensi desain disepakati.
4. Sambungkan keranjang dan alamat user ke UI akun.
5. Selesaikan inventory read-only dan approval plan pada
   `verification/e10_remote_checkout_approval.md`.
6. Deploy hanya lima function v2 setelah migration dan secret disetujui.
7. Jalankan smoke test checkout dan payment Sandbox sebelum mengaktifkan gate
   Flutter.
