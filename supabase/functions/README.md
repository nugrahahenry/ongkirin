# Supabase Edge Functions

## `create-checkout`

`create-checkout` menerima `CheckoutDraft` dari Flutter melalui session Supabase.

Server memverifikasi user, mengambil ulang alamat dan produk dari PostgreSQL, memeriksa stok, menghitung ongkir RajaOngkir, lalu menyimpan `orders`, `order_items`, dan `shipping_quotes`.

Client tidak mengirim subtotal, shipping cost, atau total sebagai nilai tepercaya. Payment gateway belum dipanggil pada fungsi ini. Tahap berikutnya dapat membuat token Midtrans setelah order pending berhasil dibuat.

Fungsi ini belum mengurangi stok. Stok dikurangi secara atomik saat pembayaran berhasil melalui webhook dan RPC transaksi.

## `create-checkout-quote-v2`

Ini adalah candidate E3 yang belum dideploy. Function memverifikasi bearer
session, mengambil ulang alamat milik user, store aktif, produk aktif, berat,
sellable stock, dan cart generation, lalu meminta quote RajaOngkir untuk konteks
yang sudah divalidasi. Hasilnya disimpan ke `e3_checkout_quotes` dengan hash
snapshot, expiry server, dan total integer.

Dengan `discover_only=true`, function yang sama mengembalikan daftar layanan
RajaOngkir yang tersedia untuk rute dan berat server tanpa menyimpan quote.
Quote final tetap dikirim dengan satu `courier_code` dan `courier_service` yang
dipilih user.

Function ini tidak membuat order, reservation, invoice, atau payment session.
`commit_checkout_v2` dipanggil oleh trusted backend setelah quote diterima.
Atur `ONGKIRIN_APP_ORIGIN` sebelum deployment agar CORS tidak memakai wildcard.
Jangan deploy atau aktifkan function ini pada linked project tanpa approval dan
runtime evidence.

## `create-payment`

`create-payment` menerima `order_id` dari user yang sudah login, memeriksa kepemilikan order, membuat transaksi Midtrans Snap, lalu menyimpan token pending ke tabel `payments`.

Set `MIDTRANS_ENVIRONMENT=sandbox` untuk pengujian. Gunakan `production` setelah akun Midtrans aktif.

## `create-payment-v2`

Ini adalah candidate E3 yang belum dideploy. Function hanya menerima order v2
milik session aktif dan hanya menghubungi Midtrans Sandbox. Claim RPC membuat
lease generation sebelum request provider. Request lain menerima state
`creating`, `ready`, atau `unknown` tanpa membuat provider session kedua.

Token dan redirect URL disimpan melalui compare-and-set generation. Timeout,
response provider yang tidak valid, atau kegagalan persist membuat state
`unknown` untuk reconciliation. Candidate migration `20261221002200` membuat
state `unknown` dapat memperoleh lease baru selama order masih pending, sehingga
percobaan Snap berikutnya tidak membuat order baru. Function tidak mengubah
order menjadi paid dan tidak melakukan finalisasi inventory.

## `commit-checkout-v2`

Wrapper authenticated ini memvalidasi bearer session lalu memanggil RPC
service-only `commit_checkout_v2` dengan `quote_id` dan UUID idempotency key.
RPC membuat order pending, reservation, invoice, cart claim, dan payment
session secara atomik. Function ini adalah candidate lokal dan belum dideploy.

## `refresh-payment-status-v2`

Ini adalah candidate E3 Sandbox untuk status reconciliation yang diminta oleh
user login. Function mengambil `merchant_order_id` dari payment session v2,
menghubungi `https://api.sandbox.midtrans.com`, memvalidasi status, nominal,
currency IDR, dan transaction ID, lalu membuat event hash canonical untuk RPC
`apply_verified_payment_v2`. Status `settlement` atau `capture` hanya dapat
menjadi paid bila fraud status `accept`. Status `deny`, `cancel`, dan `failure`
dicatat sebagai percobaan retryable agar reservation tetap held. Hanya status
provider `expire` yang meminta release dengan flag terminal eksplisit. Raw response provider
tidak ditulis ke database. Function belum dideploy dan belum dipanggil ke
Midtrans.

## `midtrans-webhook-v2`

Ini adalah candidate E3 Sandbox untuk notification Midtrans. Function
memverifikasi `signature_key` dengan `MIDTRANS_SERVER_KEY`, mencocokkan order v2,
nominal, dan currency IDR, lalu mengirim event hash canonical ke
`apply_verified_payment_v2`. Raw notification tidak ditulis ke database. Event
duplicate atau `review_required` di-acknowledge setelah tercatat supaya provider
tidak membuat retry tanpa batas. Legacy `midtrans-webhook` tidak digunakan untuk
order v2. Function belum dideploy.

### Batas waktu bayar & invoice (migration 025)

- Order v2 mendapat `payment_expires_at = now() + 24 jam` (trigger). `create-payment-v2`
  mengirim Snap `expiry` yang sama dan menjawab `409 ORDER_EXPIRED` setelah batas lewat.
- `refresh-payment-status-v2`: Midtrans `status_code "404"` (belum memilih metode)
  → `202 awaiting_payment`; jika batas lewat → `expire_unpaid_order_v2` → `200 expired`.
- Webhook dan refresh memanggil `record_payment_method_v2` setelah settlement/capture.
- Sweeper `expire_stale_orders_v2(grace, limit)` untuk pg_cron (runbook 03).
- Invoice untuk client: RPC `get_my_invoice_v2(p_order_id)` (authenticated, pemilik saja).

## `midtrans-webhook`

Pasang URL berikut pada pengaturan notification Midtrans:

```text
https://ayqkjvvlsyblpekmencd.supabase.co/functions/v1/midtrans-webhook
```

Function memverifikasi `signature_key` dan nominal order, memperbarui status pembayaran, lalu memanggil `finalize_paid_order` hanya untuk notifikasi pembayaran valid. Notifikasi paid yang diulang tidak mengurangi stok dua kali. RPC juga menghapus item keranjang yang sudah masuk order.

### Secrets

Set secrets melalui Supabase CLI atau Dashboard setelah owner menyetujui target
project. Jangan memasukkan nilainya ke repository, Flutter, browser bundle, atau
chat.

Function v2 membaca secret berikut.

```text
SUPABASE_SERVICE_ROLE_KEY atau SUPABASE_SECRET_KEY
RAJAONGKIR_API_KEY
MIDTRANS_SERVER_KEY
MIDTRANS_ENVIRONMENT=sandbox
ONGKIRIN_APP_ORIGIN
```

`midtrans-webhook-v2` menghitung `signature_key` dari `MIDTRANS_SERVER_KEY`.
`MIDTRANS_SIGNATURE_SECRET` tidak dibaca oleh implementasi v2 saat ini.
API key RajaOngkir untuk proxy Flutter Web tetap disimpan terpisah di
`proxy/.env`.

### Deploy v2

Deploy hanya setelah migration inventory, SQL reconciliation, secrets, dan
function smoke test mendapat approval. Jangan mengaktifkan feature flag Flutter
sebelum semua function berikut berhasil diverifikasi.

```powershell
supabase functions deploy create-checkout-quote-v2 --project-ref ayqkjvvlsyblpekmencd
supabase functions deploy commit-checkout-v2 --project-ref ayqkjvvlsyblpekmencd
supabase functions deploy create-payment-v2 --project-ref ayqkjvvlsyblpekmencd
supabase functions deploy refresh-payment-status-v2 --project-ref ayqkjvvlsyblpekmencd
supabase functions deploy midtrans-webhook-v2 --project-ref ayqkjvvlsyblpekmencd --no-verify-jwt
```

The Supabase runtime provides `SUPABASE_URL` automatically. Keep the service
role or secret key in the project secret manager only.

`midtrans-webhook-v2` menerima notification langsung dari Midtrans dan
memverifikasi `signature_key` sendiri, sehingga function tersebut harus
dideploy dengan `--no-verify-jwt`. Empat function lain tetap memakai bearer
session dan tidak memakai flag tersebut.

The complete approval sequence is recorded in
`supabase/verification/e10_remote_checkout_approval.md`.

## `admin-products`

CRUD barang untuk admin (GET list/detail, POST, PATCH, DELETE arsip atau
`?hard=true`). Function memverifikasi bearer session, lalu memanggil RPC
service-only `admin_*_product` dari migration `20261222002300`. Setiap RPC
mengecek ulang bahwa actor adalah admin dengan email terkonfirmasi. Logika
handler ada di `handler.mjs` supaya bisa dites di Node (`supabase/tests`).
Deploy tanpa `--no-verify-jwt`. Langkah lengkap ada di
`HENRY-RUNBOOK-01-CRUD-BARANG.md`.

## `admin-orders`

Pengiriman pesanan oleh admin (migration 026). Deploy dengan JWT aktif (tanpa
`--no-verify-jwt`). Function memverifikasi bearer token, lalu memanggil RPC
service-only yang mengecek `admin_assert_actor`.

- `GET /admin-orders?status=processing|shipped|completed|cancelled|pending|all&limit=&offset=`
  → `admin_list_orders` (termasuk data penerima untuk pengiriman).
- `POST /admin-orders/:id/ship` body `{"tracking_number": "..."}` → `admin_mark_order_shipped`
  (`processing` + `paid` → `shipped`; resi sama = replay aman).

Sisi pembeli langsung lewat PostgREST: RPC `confirm_order_received(p_order_id)`
dan tabel `order_status_events` (timeline, RLS pemilik). Sweeper
`complete_stale_shipments_v2` menyelesaikan otomatis pengiriman > 7 hari.
