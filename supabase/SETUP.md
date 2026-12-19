# Ongkirin Supabase Setup

Dokumen ini menjadi rujukan utama untuk database PostgreSQL Ongkirin di Supabase.

Flow lengkap checkout, payment, dan webhook ada di [`BACKEND_FLOW.md`](BACKEND_FLOW.md).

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

Checkout uses a `CheckoutDraft` payload containing only the address, route, courier, weight, and product quantities. The client does not send subtotal, shipping cost, or total as trusted values. A backend or Edge Function must reload product prices, validate stock, request the shipping quote, and calculate the final order total.

The initial `supabase/functions/create-checkout/index.ts` implementation now performs that validation and creates a pending order with its line items and selected shipping quote. `create-payment` creates a Midtrans Snap Sandbox transaction, while `midtrans-webhook` verifies notifications and finalizes paid orders.

Flutter menyediakan `CheckoutController` untuk memisahkan state pembuatan order dari state Snap token. Screen checkout dapat memilih cara menampilkan `payment.redirectUrl` atau menjalankan Snap.js berdasarkan referensi UI yang disepakati.

## Next integration order

1. Tambahkan client Supabase ke Flutter menggunakan URL dan publishable key.
2. Implementasikan registrasi, login, dan session restore.
3. Sambungkan katalog produk dari `products` ke UI setelah referensi desain disepakati.
4. Sambungkan keranjang dan alamat user ke UI akun.
5. Deploy `supabase/functions/create-checkout` dan set secret RajaOngkir di Supabase.
6. Set Midtrans Sandbox secrets and configure the webhook URL.
7. Sambungkan riwayat pesanan dan invoice.
