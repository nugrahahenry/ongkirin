# Kontrak Admin A1–A2

Baseline integrasi `origin/main` pada `062d305`. [AD-05](ad05_backend_readiness.md) memuat keputusan G02–G09. [Fixture v1](ad05_read_contract_v1.json) tetap menjadi referensi bentuk A1 dan ilustrasi DTO fase selanjutnya.

## A1 yang tersedia di source

`POST admin-read-v1` menerima body `{"operation":"ADM-CAP"}` atau salah satu operasi di bawah. Scope ditentukan server. A1 menolak filter, ID target, query string, dan field tambahan.

| Operation | Scope | Data |
| --- | --- | --- |
| `ADM-CAP` | `own` | `role`, `capabilities[]` dari capability database terkini. |
| `ADM-PROFILE` | `own` | `id`, `full_name`, `role` milik caller. |
| `ADM-STORES` | `demo` | `items[]` berisi `id`, `name`, `district`, `city`, `province`, `address_line`, `rajaongkir_location_id`, `packing_weight_grams`. Hanya toko aktif yang di-allowlist dengan alamat fasilitas cocok. Koordinat diperiksa rentangnya di DB tetapi tidak dikirim. Lokasi peta tetap membutuhkan bukti koordinat terverifikasi. Urutan nama lalu ID. |

Envelope v1 memuat `schema_version`, `operation`, `scope_label`, `as_of`, `data_status`, dan `data`. Auth memverifikasi bearer sebelum Edge meneruskan subject/session ke RPC service-only. SQL mengecek kecocokan sesi, `not_after`, konfirmasi, ban, role, dan capability saat request. `UserProfile.isAdmin` tidak dipakai sebagai otorisasi. `Cache-Control: no-store`. Gate `ONGKIRIN_ADMIN_A1_ENABLED` default tertutup. Pada gate terbuka, sesi invalid/dicabut mendapat 401 dan caller tanpa capability mendapat 403. Gate tertutup atau backend tidak sehat memberi 503. Preflight DB tidak menggantikan smoke Auth/Edge pada target demo.

## A2 read-only yang tersedia di source

`POST admin-catalog-read-v2` memakai envelope v2 dan gate server terpisah.
Implementasi mencakup dua operasi produk di tabel. A1 `ADM-CAP` menunjukkan
grant capability operator; kemampuan memanggil A2 juga memerlukan gate A2.
Rollout masih menunggu preflight dan smoke Auth/Edge pada proyek demo.

| Operation | Scope | Definisi dan kesiapan |
| --- | --- | --- |
| `ADM-METRICS-P` | `demo` | `active_products` = jumlah SKU demo aktif. `low_stock` = jumlah SKU demo aktif dengan `available_qty <= T`. Usulan `T=5`, termasuk nol, menunggu owner. Agregat pada snapshot SQL yang sama. |
| `ADM-CATALOG-L` | `demo` | DTO katalog AD-05 dengan ID/slug/SKU, nama/deskripsi, `category_id` authoritative, harga Rupiah integer, berat gram nullable, unit, image URL nullable, `stock`, `reserved_stock`, `available_qty`, `is_active`, `is_bundle`, `is_demo`, `integrity_flags`. `available_qty = stock - reserved_stock` hanya saat valid. Nilai hilang atau `reserved_stock > stock` memberi `null` + flag; jangan jepit agar tampak valid. |
| `ADM-METRICS-O` | `isolated_demo` | Fase akses order (AD-05 A4, G06–G07). `pending_payment` = v2 `status_kind = pending` atau `attemptFailed` yang masih dapat dibayar, dengan review precedence. `fulfillment_review` = jumlah v2 dengan flag database `true`, terpisah dari classifier review gabungan. Jika evidence belum cukup untuk menentukan jumlah exact, metrik tersebut unavailable. |
| `ADM-ORDER-L` | `isolated_demo` | Fase A4. Allowlist default: `id`, `invoice_number`, `status`, `payment_status`, `fulfillment_review`, `total`, `courier_name`, `courier_service`, `checkout_version`, `created_at`, `status_kind`, `status_group`. Tidak menyertakan data penerima, alamat, telepon, email, user ID, token/URL Snap atau ID/payload provider. PII dan ekspor tetap tertutup. |
| `ADM-ORDER-D` | `isolated_demo` | Detail dengan izin terpisah di [stack lokal A4](../functions/README.md#admin-orders-read-v1). Tambahan field `subtotal`, `shipping_cost`, `courier_etd` dan `payment_expires_at` bila tersedia. |

Nama snake_case di atas adalah target wire untuk kontrak baru yang belum deploy. Adapter fixture v1 memetakan `activeProducts` → `active_products`, `lowStock` → `low_stock`, `pendingPayment` → `pending_payment`, `reviewFlag` → `fulfillment_review`, `available_quantity` → `available_qty`. Pertahankan bentuk A1 v1. Metrik produk dan pesanan dipanggil dengan capability terpisah, lalu dipetakan ke dashboard. Contoh agregat produk sintetis dengan scope terverifikasi kosong:

```json
{
  "schema_version": 2,
  "operation": "ADM-METRICS-P",
  "scope_label": "demo",
  "as_of": "2026-01-01T00:00:00Z",
  "data_status": "ready",
  "data": {
    "active_products": { "value": 0, "status": "ready" },
    "low_stock": { "value": null, "status": "unavailable" },
    "low_stock_threshold": null
  }
}
```

`ready/0` memerlukan scope dan sumber yang valid serta hasil hitung exact nol. `unavailable/null` berlaku untuk metrik yang sumber, scope, threshold, atau classifier belum sah. Bila seluruh operasi gagal/tertutup kembalikan envelope error dengan `data: null` dan kode tetap. Jangan menghitung dari halaman list atau merge hasil delapan request REST. Gunakan satu statement snapshot, allowlist kolom dan capability spesifik per operasi. Katalog `is_demo IS TRUE` wajib. Order memakai proyek demo terisolasi yang telah dibuktikan, atau lineage immutable yang akan ditetapkan terpisah. Jangan infer scope dari flag kosong, Midtrans Sandbox, lokasi checkout, atau produk saat ini.

List memakai `limit=25` default, maksimum 50, serta filter opsional `category_id` dan `is_active`. Urut produk `slug COLLATE "C", id` naik dengan keyset. Untuk order A4, kandidat urutannya `created_at, id` turun. Cursor opaque berversi ditandatangani server dan mengikat scope, operator, issuer, filter, limit, sort, dan tuple terakhir. Beri 422 pada cursor rusak atau mismatch. Autentikasi dan periksa capability kembali setiap halaman. `as_of` adalah snapshot per request dan perubahan katalog antarhalaman dapat memindahkan item. Query agregat exact terpisah dari halaman. Untuk urutan dan filter baru, uji `EXPLAIN` pada data demo sebelum menambah indeks. Harga nol hanya kandidat untuk draft dan harga nol pada SKU aktif ditandai `ACTIVE_PRICE_ZERO`. Image URL tetap `null` sampai origin/bucket disetujui.

[Migration A2](../migrations/20261228152634_ad05_admin_catalog_read_v2.sql) menambah dua nama capability tanpa provisioning dan konfigurasi threshold privat tanpa nilai awal. [Fixture SQL](ad05_admin_a2_local.sql) hanya berjalan di DB disposable loopback. Jalankan [preflight A1](ad05_a1_database_preflight.sql) dan [preflight A2](ad05_a2_database_preflight.sql) sebelum dan sesudah apply yang disetujui pada proyek demo. Hasil A2 memeriksa RPC/helper service-only, RLS dan grant langsung pada `catalog_settings`, serta hash pembanding. Schema `ongkirin_admin` di luar exposed schemas harus diverifikasi melalui konfigurasi Data API. Proses apply, provisioning capability, dan aktivasi flag perlu approval terpisah. Matikan flag A2 dan cabut capability terkait jika rollback operasional dibutuhkan.

## Bukti smoke lokal gabungan

Baseline source `99583fb` diuji di Supabase disposable loopback memakai Docker
Linux 29.7.2, PostgreSQL 17, GoTrue dan Edge Runtime. Admin menerima 200 untuk
lima operasi termasuk dua halaman katalog. User biasa menerima 403 untuk lima
operasi. Cursor dengan filter baru menerima 422. Setelah logout, token yang
belum expired menerima 401 untuk CAP, metrik dan katalog. Seluruh 15 pemeriksaan
HTTP sesuai harapan. Sesi fixture tersisa nol. Fixture memuat dua produk demo
dan satu di luar demo, satu toko yang disetujui, serta threshold kosong. Metrik
lulus hitungan exact satu SKU aktif dan `low_stock: unavailable/null`.

Kedua preflight lulus di stack yang sama. Simulasi grant `PUBLIC EXECUTE` dan
grant kolom `authenticated` membuat preflight A2 gagal, dan rollback
mengembalikan hasil lulus. Registry npm ditolak trust store container. Salinan
uji mengalihkan dua import saja ke bundle SDK 2.112.3 yang sudah ada di cache.
TLS tetap aktif dan source fungsi di repo tetap memakai import npm existing.
Smoke hosted menunggu identitas proyek demo terverifikasi dan persetujuan owner.

## Adaptor Flutter untuk uji lokal

`AdminReadRepository` membaca lima operasi A1–A2 dengan DTO terpisah dari
fixture tampilan. Adaptor menerima `http.Client` dan pembaca sesi yang sama
dengan Auth aplikasi. Adaptor default off dan hanya menerima origin HTTP
`127.0.0.1` serta key publishable/legacy anon. Server tetap memutuskan akses
pada setiap request. Respons dibuang jika sesi berubah saat request berjalan.

Pemetaan menjaga `0` exact, metrik unavailable/null, katalog kosong, dan
cursor akhir sebagai kondisi berbeda. Kontrak versi, operasi, scope, profil
milik caller, dan SKU demo diverifikasi sebelum hasil diteruskan.

`lib/main_admin_local.dart` adalah entry point review terpisah untuk Chrome
pada origin `http://127.0.0.1`. Berikan `ONGKIRIN_ADMIN_LOCAL_URL` dan
`ONGKIRIN_ADMIN_LOCAL_PUBLISHABLE_KEY` melalui Dart defines yang khusus stack
disposable. Izinkan origin web review yang sama melalui `ONGKIRIN_APP_ORIGIN`
di Edge lokal, lalu gunakan akun fixture Auth. Panel memeriksa `ADM-CAP`
sebelum membuka workspace dan memakai endpoint read-only untuk Ringkasan,
Produk, Toko, Profil dan Pesanan sesuai capability. Panel membaca katalog demo per 50 baris sampai
cursor habis sebelum menjalankan pencarian dan filter. Cursor atau produk
berulang menghentikan pemuatan. Panel lama A0 tetap offline dan akses
hosted menunggu gate demo.

Pada stack lokal yang juga memasang [A3](../functions/README.md#admin-stock-v1),
menu Produk menampilkan aksi per capability. Untuk menguji semua aksi, gunakan
operator fixture dengan ADM-CAP, ADM-METRICS-P, ADM-CATALOG-L, ADM-CREATE,
ADM-EDIT, ADM-STOCK, dan ADM-ACTIVE. Hak baca tidak memberi hak tulis.
Pilih Tambah produk, simpan draf, lalu gunakan menu baris untuk mengedit
metadata, mengatur stok fisik dan mengaktifkan atau mengarsipkan produk.
SKU dan slug hanya diisi saat membuat draf. Semua operasi membaca ulang
snapshot di server ketika dialog dibuka. Aksi stok dan katalog tidak
tersedia untuk bundel. Coba lagi mengirim ulang permintaan yang sama saat
hasilnya belum jelas selama dialog masih terbuka. Jika dialog sudah ditutup
atau browser dimuat ulang, periksa katalog terbaru sebelum mengulang tindakan.

Untuk regresi adaptor dan panel lokal, jalankan
`flutter test --no-pub test/admin_read_repository_test.dart test/admin_local_workspace_test.dart`.

`admin-audit-v2` masih kontrak operator legacy. Auth `getUser` dan `profiles.role` server-side dengan no-store, tetapi tanpa fencing revocation dan capability per operasi. Delapan query REST independen tidak punya snapshot/paging bersama, sehingga dapat terpotong dan salah hitung. Claim paid yang sah `preserved` bisa ditandai anomali. Pertahankan untuk audit existing sesuai otorisasi yang berlaku; A1/A2 baru tidak bergantung pada hasilnya. Jangan promosikan legacy ke dashboard. Sebelum A2/A4: buktikan `401/403`, validasi scope/PII, kasus kosong/unavailable, pagination mismatch dan page boundary, snapshot count, paritas classifier pending/review/expiry dan rotasi transaksi. Operasi Admin ini tidak memanggil provider dan tidak merekonsiliasi order.

Rujukan platform: [Supabase RLS](https://supabase.com/docs/guides/database/postgres/row-level-security), [Data API grants dan RLS](https://supabase.com/docs/guides/api/securing-your-api), [Auth sessions](https://supabase.com/docs/guides/auth/sessions).
