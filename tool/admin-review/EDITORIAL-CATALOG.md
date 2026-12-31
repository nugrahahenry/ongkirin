# Katalog editorial di Supabase lokal

Runner `node tool/admin-local.mjs` memasang katalog E1 di volume A5 yang sama dengan Admin. Buka [Toko lokal](http://127.0.0.1:5194/?shop=1). Proses ini tidak membutuhkan pembayaran.

## Data yang dipakai

- Sumber harga, bobot, stok awal dan komposisi adalah [seed E1](../../supabase/seed/e1_demo_catalog.sql). Enam produk lama berawalan `OKR-` tetap memakai ID dan SKU semula. Varian E1 yang namanya sama mendapat keterangan ukuran atau berat pada waktu pemasangan lokal.
- Runner hanya memasang 30 SKU sekaligus jika belum ada satu pun. Jika sudah lengkap, perubahan Admin dan reservasi dipertahankan. Jika sebagian SKU sudah ada atau jenis produknya bentrok, runner berhenti. Periksa konflik SKU sebelum mencoba kembali.
- [Definisi editorial Flutter](../../lib/data/models/catalog_page.dart) menentukan urutan. Home dan Toko membaca katalog aktif lintas halaman. Jumlah awal dapat berkurang ketika produk dinonaktifkan.

| Koleksi | Jumlah produk awal |
| --- | ---: |
| Seller Essentials | 6 |
| Koleksi Hadiah | 5 |
| Bundling Pilihan | 3 |
| Saatnya Restock | 9 |
| Produk Unggulan | 6 |

## Batas penggunaan aset

Tujuh WebP di `assets/campaigns/` cocok dengan SHA-256 lengkap pada `active-review-candidate-manifest.csv` di Supplement v1.2. Status visual `PENDING`, runtime `NOT_APPROVED`. Gunakan untuk review lokal saja. Awalan hash berikut memudahkan pencocokan varian 512×384.

| Aset | SHA-256 awal | Penempatan |
| --- | --- | --- |
| campaign-seller-essentials | 53b5f5ac9dfa | Banner editorial |
| campaign-koleksi-hadiah | 47720ae7c591 | Banner editorial |
| campaign-bundling-pilihan | aab15ed16b49 | Banner editorial |
| campaign-saatnya-restock | 635d6a6ef7e2 | Banner editorial |
| collection-seller-starter-kit | 016a2fc8aa38 | Ilustrasi Home PKG-028 |
| collection-safe-shipping-kit | fc07ebfcd341 | Ilustrasi Home PKG-029 |
| collection-special-gift-kit | 897ce77feff4 | Ilustrasi Home PKG-030 |

Audit mencakup 30 ZIP utama dan 39 ZIP bertingkat. Semua 30 baris `SKU photo planning` dalam `master-asset-registry.csv` masih menunggu sumber. `PHOTO-SOURCE-FINDINGS.md` serta `sku-reconciliation-30.csv` belum membuktikan pemetaan foto produk. Jangan potong `supply-full-product-photo.webp` dari antarmuka atau pasangkan `unmapped-generic-kraft-carton.png` dengan SKU berdasarkan kemiripan.

Untuk foto baru, cocokkan SKU, varian fisik, sumber file, izin penggunaan, SHA-256 dan persetujuan visual. Biarkan kolom foto kosong sampai ada bukti tersebut. Katalog dan keranjang memprioritaskan `products.image_url`. Jika kosong, di mode lokal keduanya membaca satu entri pertama `product_images` menurut `sort_order, id`, dengan ID produk yang cocok dan URL objek publik dari origin Supabase lokal. Ketersediaan Storage dan berkas gambar perlu diuji saat menerima foto pertama. Ilustrasi paket tidak masuk ke galeri, keranjang, atau snapshot transaksi.

## Pengujian ulang

### Kelola foto dari Admin

Fitur ini khusus runner A5 lokal. Docker memerlukan image `supabase/storage-api:v1.112.8` di cache. Runner biasa memakai `--pull never` dan tetap dapat membuka toko tanpa menu foto jika image belum ada. Jalankan `node tool/admin-local.mjs --check` untuk memeriksa prasyarat. Setelah image tersedia, mulai ulang runner. Gunakan mode yang sama seperti sebelumnya jika pengujian lain memerlukan proxy atau Sandbox.

Saat pertama kali berjalan dengan Storage, runner menginisialisasi login layanan `supabase_storage_admin` hanya bila belum memiliki password di volume A5. Storage memakai volume Docker `photos` di jaringan internal. Kong hanya meneruskan pembacaan foto. Jangan gunakan data pribadi untuk foto draf karena objek yang alamatnya diketahui dapat dibaca publik pada loopback.

1. Buka [Admin lokal](http://127.0.0.1:5194/), masuk sebagai operator dan buka Produk. Pilih **Kelola foto** di menu tindakan produk atau tombol paket.
2. Pilih **Tambah foto** untuk JPG, PNG atau WebP sampai 4 MB. Tinjau pratinjau lalu pilih **Unggah**. Browser mengubah gambar menjadi JPEG tanpa metadata asli, paling besar 1080 piksel dan 384 KiB.
3. Pilih foto dan tekan **Jadikan utama** atau gunakan panah untuk memindahkannya. Foto di urutan pertama menjadi sampul. Maksimum delapan foto.
4. **Ganti foto** mempertahankan posisi dan ID entri. URL file berubah agar cache lama tidak menutupi penggantian. Jika data berubah di sesi lain, pilih **Muat ulang**. Jika respons terputus, **Coba lagi** mengirim ulang permintaan yang sama.
5. Buka ulang detail atau gunakan **Perbarui katalog** di Toko untuk membaca perubahan pada tab yang sudah aktif.

Setiap operasi memeriksa sesi aktif, profil Admin, izin `ADM-CATALOG-L` dan `ADM-EDIT`, serta ruang lingkup produk lokal. File yang gagal disimpan sebelum hasil transaksi dapat dipastikan mungkin masih ada di volume. Jangan hapus objek secara massal. Cocokkan dengan galeri dan sampul sebelum pembersihan melalui API Storage.

### Pemeriksaan galeri

- `node tool/admin-review/photos/check.mjs` memeriksa transaksi dan izin SQL dengan rollback. Pemeriksaan ini mandiri dari Storage.
- `node --test test/admin_photos_local.test.mjs` memeriksa validasi dan penanganan pengulangan.
- `node tool/refund-chrome.mjs --product-photos` menguji konversi JPG, PNG, dan WebP langsung di Chrome dengan berkas sintetis, termasuk penolakan format dan ukuran yang salah. Perintah ini tidak menjalankan alur refund.
- `flutter test --no-pub --dart-define=ONGKIRIN_ADMIN_REVIEW=true --dart-define=SUPABASE_URL=http://127.0.0.1:56821 --dart-define=ONGKIRIN_LOCAL_PHOTOS=true test/admin_photo_gallery_test.dart` menguji alur antarmuka dengan respons HTTP terisolasi.
- Saat Storage aktif, runner menguji unggah dan baca balik JPEG di produk sementara yang tidak dipublikasikan, lalu membersihkannya. Cari `PASS Storage lokal` pada log runner sebelum menyatakan integrasi Storage lulus.

### Katalog dan bundling

Jalankan ketika runner lokal sudah siap. Pemeriksaan pertama mengulang seed dalam transaksi yang di-rollback. Pemeriksaan kedua memakai GET ke toko loopback dan konfigurasi tes tanpa kunci akun. Uji kelengkapan ini mengasumsikan semua SKU E1 masih aktif.

```powershell
node tool/admin-review/check-editorial-catalog.mjs
flutter test --no-pub --dart-define=ONGKIRIN_ADMIN_REVIEW=true --dart-define=SUPABASE_URL=http://127.0.0.1:56821 --dart-define=SUPABASE_PUBLISHABLE_KEY=local-catalog-test tool/admin-review/editorial_local_test.dart test/shop_browse_ux_test.dart
```
