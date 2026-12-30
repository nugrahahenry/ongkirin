# Supabase Edge Functions

## `admin-read-v1`

AD-05 A1 menerima `POST` dengan bearer sesi pengguna dan body JSON seperti
`{"operation":"ADM-CAP"}`. Operation lain yang didukung adalah `ADM-STORES`
dan `ADM-PROFILE`. Gunakan envelope v1 dari
[fixture kontrak AD-05](../verification/ad05_read_contract_v1.json).

Secara default endpoint terkunci. `ONGKIRIN_ADMIN_A1_ENABLED` harus bernilai
`true` agar handler melakukan request Auth dan RPC. Jalur ini memakai konfigurasi
Supabase server yang sudah ada. `ONGKIRIN_APP_ORIGIN` membatasi CORS. Issuer JWT
default adalah `SUPABASE_URL` ditambah `/auth/v1`. Override server
`ONGKIRIN_ADMIN_A1_JWT_ISSUER` tersedia bila URL Auth publik berbeda dari URL API
internal, misalnya pada stack lokal.

Setiap request memeriksa token melalui Supabase Auth. RPC service-only memeriksa
baris sesi, expiry, status akun, role admin, dan capability operasi pada snapshot
yang sama dengan pembacaan. Kedua allowlist migration mulai kosong. Owner hanya
memberikan capability pada operator demo yang disetujui dan menyetujui alamat
fasilitas toko yang dapat tampil. Perubahan alamat mengeluarkan toko dari hasil
sampai disetujui ulang. Profil hanya memuat ID, nama, dan role milik caller.

Sebelum binding live, verifikasi JWT dan konfigurasi masa berlaku sesi di
environment demo. Jalankan smoke operator, user biasa, dan sesi yang sudah
dicabut melalui Edge gateway. Status rollout dan uji lokal ada di
[catatan AD-05](../verification/ad05_backend_readiness.md).

Jalankan `node supabase/verification/admin_a1_smoke.mjs` setelah Auth fixture,
RPC dan function tersedia di demo. Atur `ONGKIRIN_A1_SMOKE_URL`,
`ONGKIRIN_A1_SMOKE_DEMO_REF` untuk hosted, dan `ONGKIRIN_A1_SMOKE_PUBLISHABLE_KEY`
untuk target tersebut. Masukkan `ONGKIRIN_A1_SMOKE_ADMIN_EMAIL`,
`ONGKIRIN_A1_SMOKE_ADMIN_PASSWORD`, `ONGKIRIN_A1_SMOKE_USER_EMAIL`, dan
`ONGKIRIN_A1_SMOKE_USER_PASSWORD` melalui environment proses sementara.
Isi `ONGKIRIN_A1_SMOKE_STORE_IDS` dengan daftar ID fixture toko yang disetujui,
dipisahkan koma. Runner menolak target production dan mencetak nama operasi,
peran fixture, dan status HTTP. Logout menggunakan scope `local` pada sesi
yang dibuat runner.

Untuk smoke gabungan A1–A2, isi juga `ONGKIRIN_A2_SMOKE_PRODUCT_IDS` dengan
2–10 UUID produk demo menurut urutan slug dan `ONGKIRIN_A2_SMOKE_ACTIVE_PRODUCTS`
dengan jumlah aktif exact. Fixture gabungan memiliki tiga capability A1 dan dua
capability A2, daftar produk demo yang persis cocok dengan UUID tersebut, serta
threshold stok yang belum diisi. Runner memeriksa pagination dan cursor mismatch
sebelum mencabut sesi uji.

## `admin-catalog-read-v2`

A2 demo menerima `POST` dengan bearer pengguna dan salah satu bentuk body berikut.

- `{"operation":"ADM-METRICS-P"}` untuk metrik exact SKU aktif demo dan stok rendah.
- `{"operation":"ADM-CATALOG-L","is_active":true,"limit":25}` untuk daftar. Filter
  opsional lain ialah `category_id`. Kirim ulang filter dan limit yang sama bersama
  `cursor` dari `next_cursor` untuk melanjutkan halaman.

Route A2 ditutup secara default dan memerlukan `ONGKIRIN_ADMIN_A2_ENABLED=true`
serta `ONGKIRIN_ADMIN_A2_CURSOR_SECRET` server-only yang acak dan minimal 32 byte
pada target demo yang disetujui. Secret berbeda per proyek. Override issuer
`ONGKIRIN_ADMIN_A2_JWT_ISSUER` hanya diperlukan bila issuer A2 berbeda dari
konfigurasi A1 atau default proyek. Gate A1 dan A2 diatur terpisah.

Edge memakai Auth yang sama dengan A1. RPC `admin_catalog_read_v2`
dibatasi service_role, mengecek sesi dan capability per operasi, lalu membaca
hanya `is_demo IS TRUE`. Cursor ditandatangani server dan terikat filter, urutan,
limit, issuer, dan operator. Rotasi secret mengakhiri cursor lama; ulangi
pagination dari halaman pertama. Threshold stok berasal dari konfigurasi
privat yang mulai kosong, sehingga low stock tetap `unavailable/null` sampai
owner menyetujui dan mengisi threshold.

Lihat [kontrak rollout](../verification/ad05_a1_a2_rollout_contract.md),
[preflight metadata A2](../verification/ad05_a2_database_preflight.sql) dan
[regresi SQL disposable](../verification/ad05_admin_a2_local.sql).
Preview Flutter A0 masih memakai fixture offline.

## `admin-stock-v1`

Endpoint A3 lokal menerima POST dengan bearer operator. Aktif hanya di stack uji
disposable dengan `ONGKIRIN_ADMIN_A3_ENABLED=true`, issuer Auth loopback di
`ONGKIRIN_ADMIN_A1_JWT_ISSUER`, serta gateway lokal Kong atau loopback. Auth
memverifikasi token. RPC `admin_stock_v1` hanya untuk service_role, memeriksa
sesi aktif, akun terkonfirmasi, role admin, dan capability `ADM-STOCK` pada setiap
request, termasuk replay. Migration tidak memberikan capability kepada operator.
Izin tanpa ADM-STOCK tidak memberi akses penyesuaian stok di panel lokal.

1. Baca `{"operation":"ADM-STOCK-GET","id":"00000000-0000-4000-8000-000000000031"}`.
   Gunakan `data.revision` sebagai string persis dari respons. Data juga berisi
   `id`, `stock`, `reserved_stock`, dan `available_qty`.
2. Kirim target stok fisik absolut. Contoh berikut memakai ID dan revisi sintetis.

```json
{
  "operation": "ADM-STOCK",
  "id": "00000000-0000-4000-8000-000000000031",
  "target_stock": 9,
  "reason": "restock",
  "expected_revision": "45",
  "idempotency_key": "00000000-0000-4000-8000-000000000099"
}
```

Kode lokal mengikuti pilihan form A0. `restock` menambah stok, `damaged`
mengurangi stok, `stocktake` dan `correction` dapat mengubah stok ke kedua arah.
Hanya SKU demo non-bundle. Nilai harus integer 0–2147483647. Field lain ditolak.
Respons v1 memuat `data.outcome` (applied/replayed), `correlation_id`, `revision`
dan `authoritative_row` saat penerapan. Setelah timeout, retry memakai body
yang sama. Baca ulang stok terbaru setelah replay. Konflik revisi, key dengan
payload berbeda, target di bawah reservasi, tanpa perubahan atau arah yang
keliru memberi 409. Muat ulang dan minta operator meninjau target baru sebelum
mengirim permintaan baru. SKU hilang atau di luar scope sama-sama memberi 404.

## `admin-catalog-write-v1`

Gate lokal dan autentikasi mengikuti `admin-stock-v1`. Setiap operasi memerlukan
`ADM-CATALOG-L` dan capability operasi terkait. Awali dengan POST
`{"operation":"ADM-CREATE-GET"}` untuk daftar kategori aktif. Untuk edit dan
perubahan status, kirim `ADM-EDIT-GET` atau `ADM-ACTIVE-GET` dengan `id` SKU.
Respons memuat `categories` dan `product` beserta revisi. Gunakan revisi yang
ditampilkan saat operator menyetujui perubahan.

- `ADM-CREATE` menerima SKU, slug, nama, kategori, harga, berat, satuan, dan
  deskripsi opsional. Server menormalkan SKU dan slug serta membuat draf
  nonaktif dengan stok nol. Harga nol hanya diizinkan untuk draf.
- `ADM-EDIT` menerima patch metadata dengan `id` dan `expected_revision`.
  SKU, slug, jumlah stok, penanda demo dan bundel tidak dapat ditulis.
- `ADM-ACTIVE` menerima `id`, `expected_revision`, `is_active` dan
  `reason` berupa `publish` atau `archive`. Reservasi dan bundel aktif
  menghalangi arsip. Snapshot pesanan dipertahankan.

Ketiga operasi menerima `idempotency_key` UUID per permintaan. Retry identik
mengembalikan bukti awal. Konflik 409 meminta tinjauan operator. Respons sukses
memuat `outcome`, `correlation_id`, `revision` dan `authoritative_row` berisi
`id` serta `is_active`. URL gambar menunggu allowlist owner. Uji A3 lengkap
memerlukan kedua fungsi mutasi di stack disposable.

### Verifikasi disposable

Gunakan project lokal khusus `ongkirin-ad05-stock-<suffix>` (4–12 huruf kecil atau
angka) dengan seluruh migration repo, Auth email fixture lokal tanpa pengiriman
email, gateway, PostgREST dan Edge. Di salinan konfigurasi disposable, izinkan
handler A1, A2 dan A3 memverifikasi bearer melalui Auth dengan `verify_jwt=false`
per fungsi. Set flag dan issuer lokal A1–A3, serta cursor secret uji A2.
Jalankan [preflight A3](../verification/ad05_a3_database_preflight.sql) bersama
preflight A1–A2. Masukkan publishable key stack lokal ke
`ONGKIRIN_A3_LOCAL_PUBLISHABLE_KEY` khusus proses tes.

```powershell
node supabase/verification/ad05_stock_concurrency_local.mjs ongkirin-ad05-stock-test01 --catalog
```

Tambahkan `--dart-client` setelah `--catalog` untuk menguji adaptor Flutter
terhadap stack yang sama. Jalankan dari root repo dengan package Flutter yang
sudah tersedia. Jika `dart` di PATH berupa berkas batch, arahkan
`ONGKIRIN_A3_DART_BIN` ke `dart.exe` dari SDK setempat. Runner mengirim
sesi operator fixture ke proses Dart melalui stdin dan mencabut sesi saat
uji selesai. Perubahan hanya untuk stack disposable dan katalog sintetis.

Sesuaikan nama dengan stack uji. Runner memakai Docker lokal, mencari port
gateway dan menghubungi loopback. Runner membuat akun sintetis, SKU, quote,
order dan audit di stack disposable. Sesi dan capability fixture dicabut saat
selesai. Data sintetis lainnya bertahan di stack itu untuk inspeksi. Tutup gate
A3 pada akhir pengujian atau hentikan stack khusus ini.

## `admin-orders-read-v1`

Panel Admin A4 memakai POST dengan bearer Auth lokal. Gerbang default tertutup.
Hanya gateway lokal dan issuer Auth loopback yang diterima. Edge memeriksa
identitas, lalu RPC memeriksa sesi, konfirmasi, ban, role admin dan capability
setiap request. Ketiga operasi memiliki izin terpisah. Tidak ada penulisan
pesanan, ekspor, permintaan ke provider atau akses data penerima.

| Body | Respons `data` dalam envelope v1 dengan scope `isolated_demo` |
| --- | --- |
| `{"operation":"ADM-METRICS-O"}` | `pending_payment` dan `fulfillment_review`, masing-masing `{status,value}`. |
| `{"operation":"ADM-ORDER-L","limit":10,"status_group":"processing"}` | `items` dan `next_cursor`. Filter opsional meliputi pending, processing, completed, cancelled, review. Default 25, maksimum 50. |
| `{"operation":"ADM-ORDER-D","id":"00000000-0000-4000-8000-000000000081"}` | Satu baris dengan subtotal, ongkir, estimasi dan batas pembayaran bila tersedia. ID contoh hanya menunjukkan format. |

Urutan `created_at DESC, id DESC` mempertahankan mikrodetik. Gunakan kembali
`cursor` dengan operator, issuer, limit dan filter yang sama. Respons 422
berarti parameter tidak sesuai. Baris yang tak ditemukan atau di luar cakupan
menghasilkan 404 yang sama setelah izin detail lolos. Lihat
[keputusan A4](../verification/ad05_backend_readiness.md#g06g07-order-lintas-user-dan-classifier).

### Pengujian A4 lokal

1. Gunakan stack disposable kosong `ongkirin-ad05-orders-<suffix>` dengan
   4–12 karakter huruf kecil atau angka, seluruh migration, Auth lokal dengan
   konfirmasi otomatis akun sintetis, PostgREST, gateway dan Edge. Jangan pakai
   proyek linked. Pastikan schema privat `ongkirin_admin` tidak diekspos.
2. Pada konfigurasi disposable saja, gunakan gate A1 dan
   `ONGKIRIN_ADMIN_A4_ENABLED=true`, `ONGKIRIN_ADMIN_A1_JWT_ISSUER` sesuai
   URL Auth lokal, `ONGKIRIN_APP_ORIGIN` sesuai origin Flutter, serta
   `ONGKIRIN_ADMIN_A4_CURSOR_SECRET` acak khusus stack minimal 32 byte.
   Handler lokal memverifikasi bearer melalui Auth, sama seperti A1.
   Sertakan kedua modul `_shared/admin_read.mjs` dan `_shared/admin_cursor.mjs`
   saat menyiapkan fungsi. Jalankan [preflight A4](../verification/ad05_a4_database_preflight.sql).
3. Di proses uji, set `ONGKIRIN_A4_LOCAL_PUBLISHABLE_KEY` dari status CLI
   lokal dan bila perlu `ONGKIRIN_A4_DART_BIN` ke binary Dart. Dari root repo
   jalankan perintah berikut dengan nama stack yang sesuai.

```powershell
node supabase/verification/ad05_stock_concurrency_local.mjs ongkirin-ad05-orders-test01 --orders --dart-client
flutter test --no-pub test/admin_local_orders_test.dart
```

Runner membuat akun dan checkout sintetis, mendaftarkan tiga checkout ke
cohort privat dan menahan satu sebagai kontrol. Setelah uji, runner melepas
keanggotaan cohort, capability dan sesi fixture. Pesanan sintetis tetap tersimpan
di stack disposable. Panel lokal di `lib/main_admin_local.dart` akan menampilkan
daftar kosong bila tidak ada cohort aktif. Jangan menambahkan data asli ke
cohort uji. Setelah pengujian matikan gate A4 atau hentikan stack tersebut.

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

## `admin-audit-v2`

Authenticated read-only admin audit. The function checks the bearer session and
server-managed `profiles.role`, then returns aggregate catalog, order,
reservation, payment-session, invoice, and cart-claim integrity evidence.
It does not return recipient data and does not mutate any table.

The academic-demo implementation loads bounded demo data in the Edge Function.
Production-scale use should move these aggregates into a server-side SQL RPC.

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
supabase functions deploy admin-audit-v2 --project-ref ayqkjvvlsyblpekmencd
```

The Supabase runtime provides `SUPABASE_URL` automatically. Keep the service
role or secret key in the project secret manager only.

`midtrans-webhook-v2` menerima notification langsung dari Midtrans dan
memverifikasi `signature_key` sendiri, sehingga function tersebut harus
dideploy dengan `--no-verify-jwt`. Empat function lain tetap memakai bearer
session dan tidak memakai flag tersebut.

The complete approval sequence is recorded in
`supabase/verification/e10_remote_checkout_approval.md`.
