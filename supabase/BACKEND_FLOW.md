# Ongkirin commerce backend flow

> Dokumen ini menjelaskan kontrak checkout legacy dan dipertahankan sebagai
> referensi historis. Untuk R2 Academic Demo jangan deploy `create-checkout`,
> `create-payment`, atau `midtrans-webhook`. Gunakan function v2 dan ikuti
> `verification/e10_remote_checkout_approval.md`.

Dokumen ini menjadi kontrak backend sebelum UI katalog, alamat, checkout, dan pembayaran dibuat.

## Urutan alur utama

```mermaid
sequenceDiagram
    participant U as User app
    participant S as Supabase Auth
    participant DB as PostgreSQL
    participant C as create-checkout
    participant M as Midtrans
    participant W as midtrans-webhook

    U->>S: Sign up atau sign in
    S-->>U: Access token dan refresh token
    U->>DB: Baca katalog, simpan alamat, kelola cart
    U->>C: Kirim alamat, rute, kurir, berat, item
    C->>DB: Validasi user, alamat, harga, dan stok
    C->>C: Hitung ongkir RajaOngkir dan total server-side
    C->>DB: Simpan pending order dan shipping quote
    U->>M: Minta Snap token melalui create-payment
    M-->>U: Snap token atau redirect URL
    M->>W: Kirim status transaksi
    W->>DB: Verifikasi signature dan nominal
    W->>DB: Finalisasi order, kurangi stok, bersihkan item cart
```

## Kontrak setiap tahap

### Auth

- Client memakai `SUPABASE_URL` dan publishable key.
- Access token disimpan melalui secure storage.
- Request protected otomatis melakukan refresh ketika token kedaluwarsa.
- Google OAuth melewati Google Cloud lalu kembali ke Supabase Auth. Google Cloud tidak menjadi database user aplikasi.
- Redirect Google Web kembali ke callback Supabase, lalu aplikasi menyimpan access token dan refresh token secara lokal. Redirect URL aplikasi harus masuk allowlist Supabase.
- Secret key Supabase tidak pernah masuk Flutter, web bundle, atau APK.

Role awal dikelola oleh migration `20261219000800_role_assignments.sql`. Henry (`henrynugraha1210@gmail.com`) menjadi `admin`, Diego (`diegoadrian870@gmail.com`) menjadi `user`, dan email lain menjadi `user`. Client hanya membaca profilnya sendiri. Pemeriksaan admin tetap dilakukan oleh RLS dengan `is_admin()`, bukan oleh kondisi UI Flutter.

### Catalog and cart

- `products` dapat dibaca publik untuk produk aktif.
- `addresses`, `cart_items`, dan `orders` hanya dapat diakses oleh user pemiliknya.
- `profiles.role` tidak dapat dinaikkan oleh user biasa. Role awal dikelola oleh server.
- Harga dan stok yang dipercaya selalu dibaca ulang oleh backend.
- Cart boleh diubah sebelum checkout.

### Checkout

Client mengirim payload tanpa subtotal, ongkir, atau total.

```json
{
  "address_id": "address-uuid",
  "origin_id": 501,
  "destination_id": 202,
  "weight_grams": 1000,
  "courier_code": "jne",
  "courier_service": "REG",
  "items": [
    {
      "product_id": "product-uuid",
      "quantity": 2
    }
  ]
}
```

`create-checkout` kemudian melakukan hal berikut.

1. Verifikasi access token.
2. Verifikasi alamat milik user.
3. Baca harga dan stok terbaru dari PostgreSQL.
4. Hitung ongkir dari RajaOngkir.
5. Pastikan layanan kurir yang diminta tersedia.
6. Simpan order pending, detail produk, dan quote ongkir.
7. Kembalikan subtotal, ongkir, total, invoice, dan order ID.

Stok belum dikurangi pada tahap ini supaya order yang belum dibayar tidak mengunci stok secara permanen.

### Payment

`create-payment` hanya menerima `order_id` milik user yang sedang login.

- Order harus berstatus `pending`.
- Order yang sudah paid atau cancelled ditolak.
- Midtrans menerima total yang dihitung dari database.
- Payment row memakai unique key `order_id` dan `provider` supaya request berulang tidak membuat sesi pembayaran ganda.

### Webhook

Webhook Midtrans hanya menerima status setelah memverifikasi hal berikut.

- `signature_key` cocok dengan secret server.
- `gross_amount` sama dengan total order.
- Invoice cocok dengan order yang ada.

Status yang dipakai aplikasi.

| Midtrans | Payment | Order |
| --- | --- | --- |
| `settlement` | `paid` | `processing` |
| `capture` tanpa fraud challenge | `paid` | `processing` |
| `pending` | `pending` | `pending` |
| `expire` | `expired` | `cancelled` |
| `cancel` | `failed` | `cancelled` |
| `deny` atau `failure` | `failed` | `pending` |

RPC `finalize_paid_order` bersifat idempotent. Notifikasi paid yang sama tidak mengurangi stok dua kali. Setelah berhasil, RPC hanya menghapus item cart yang termasuk dalam order tersebut.

## Deployment order

Jalankan migration secara berurutan.

```powershell
supabase db push --project-ref ayqkjvvlsyblpekmencd
```

Deploy function setelah migration selesai.

```powershell
supabase functions deploy create-checkout --project-ref ayqkjvvlsyblpekmencd
supabase functions deploy create-payment --project-ref ayqkjvvlsyblpekmencd
supabase functions deploy midtrans-webhook --project-ref ayqkjvvlsyblpekmencd
```

Secret backend yang perlu tersedia di Supabase.

```text
SUPABASE_SECRET_KEY atau SUPABASE_SERVICE_ROLE_KEY
RAJAONGKIR_API_KEY
MIDTRANS_SERVER_KEY
MIDTRANS_SIGNATURE_SECRET
MIDTRANS_ENVIRONMENT=sandbox
```

URL webhook Midtrans.

```text
https://ayqkjvvlsyblpekmencd.supabase.co/functions/v1/midtrans-webhook
```

## Kontrak UI yang akan dibuat setelah desain disepakati

1. Login atau guest catalog.
2. Detail produk dan add to cart.
3. Daftar alamat dan form alamat.
4. Ringkasan cart.
5. Pilih alamat, asal, tujuan, berat, kurir, dan layanan.
6. Ringkasan total dari hasil server.
7. Tombol bayar melalui Snap atau redirect URL.
8. Halaman status order dan riwayat pesanan.

UI tidak boleh menampilkan total dari input client sebagai nilai final. Total final harus memakai response `create-checkout`.
