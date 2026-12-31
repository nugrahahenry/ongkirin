# Toko dan Admin dalam satu aplikasi lokal

## Cara mencoba

Gunakan komputer pribadi dengan Docker Desktop Linux dan dependensi proyek yang sudah tersedia. Dari root repo jalankan `node tool/admin-local.mjs --with-proxy`. Port 5194 melayani Flutter, 56821 untuk Supabase lokal, dan 8787 untuk proxy ongkir. Gunakan `node tool/admin-local.mjs` jika tidak perlu proxy. Lihat [prasyarat A5](ad05_a5_local_review.md).

1. Di [Admin](http://127.0.0.1:5194/), pilih **Lihat toko**. Operator otomatis diberikan oleh runner pada komputer ini. Jangan membagikan server, meneruskannya lewat tunnel, atau memakai data pelanggan asli.
2. Di [aplikasi pembeli](http://127.0.0.1:5194/?shop=1), buka **Akun** dan daftar menggunakan nama sintetis, alamat email uji baru dan kata sandi khusus. Auth lokal mengonfirmasi akun secara otomatis. Gunakan **Keluar** saat berganti pengguna.
3. Di Toko, cari barang yang tersedia. Pilih **Tambah** lalu atur jumlah di keranjang. Setelah memuat ulang browser, periksa angka keranjang. Pilihan centang hanya untuk hapus beberapa barang.
4. Dari Admin, lihat stok fisik, reservasi dan jumlah tersedia. Untuk mencoba pembaruan, gunakan barang latihan, catat stok awal, lalu simpan jumlah yang tetap mencukupi reservasi. Di Toko pilih **Perbarui katalog**. Kembalikan stok awal sesudah percobaan jika tidak terjadi perubahan lain. Muat ulang keranjang untuk membaca ulang ketersediaan.
5. Dari **Akun → Akun seller**, ajukan usaha dengan informasi sintetis. Di **Ringkasan → Perlu perhatian → Verifikasi seller**, tinjau pengajuan. Periksa hasilnya kembali dari akun pemohon. [Jalur seller terpisah](http://127.0.0.1:5194/?seller=1) memakai akun lain yang disiapkan runner.
6. Di **Analitik** gunakan **Data toko**. Angka yang belum tersedia atau terlalu sedikit untuk ditampilkan tetap kosong. **Skenario** memperlihatkan kelompok sintetis secara terpisah jika tersedia.
7. Hentikan sesi dengan `node tool/admin-local.mjs --stop`. Data tetap ada di volume Docker. Autentikasi pembeli di browser dan sesi operator memakai jalur yang berbeda.

## Audit terhadap referensi

Tinjauan menggunakan arsip aktif di `Ongkirin-Project-Archives/00-Active-Handoffs`. Acuan pengguna berasal dari Master UI/UX v1.0, suplemen v1.2 dan hasil revalidasi C.7. Acuan panel berasal dari AD-05, termasuk referensi AD-03. Tidak ada skrip ZIP yang dijalankan atau artwork yang diambil dari tangkapan layar.

| Area dan acuan | Temuan dengan dampak tertinggi | Perubahan dan cara memeriksa |
| --- | --- | --- |
| UI01, Home terhubung | Aksi belum siap menghabiskan ruang sebelum produk | Hero pendek, pencarian, tiga aksi yang dapat dipakai, ikon kategori dan produk aktif. Buka kategori sesudah pencarian untuk memastikan filter lama terlepas. |
| Toko, pencarian, keranjang | Kartu promosi tanpa SKU yang cocok mengarah ke hasil kosong. Jumlah barang tidak bisa diubah dari keranjang. | Koleksi mengikuti SKU aktif lintas halaman. Tombol hero mengarah ke katalog. Hasil kosong memiliki tindakan pemulihan. Harga, ketersediaan dan batas kuantitas mengikuti data toko. Hapus harus dikonfirmasi. |
| Akun, alamat dan pesanan | Informasi teknis terlihat di UI. Alamat lengkap terbaca dari daftar. Total nota bisa terpotong pada skala besar. | Informasi pengiriman lengkap hanya di detail. Rincian harga bisa turun baris. Login lokal hanya menawarkan metode yang didukung. |
| UI08 dan pembayaran | Pesan internal mengenai aset kurir dan status backend mengganggu alur | Petunjuk pemilihan kurir, berat dan ringkasan pembayaran memakai bahasa pengguna. Tidak ada tarif, logo kurir atau pembayaran rekaan. |
| AD-03 dan seller | Keterangan statis terlihat seperti pekerjaan tertunda. Perubahan antrean tidak terbaca saat kembali. | Empat metrik, tindakan operasional, jumlah pengajuan terpisah dari nol dan status tidak tersedia. Angka dengan tanda + adalah batas bawah. Antrean dibaca ulang saat kembali. |
| Analitik | Data contoh dapat menggantikan tampilan saat data toko kosong | Data toko selalu tampil pertama. Skenario hanya dipilih secara eksplisit. |

## Batas penggunaan

- A5 menyambungkan Auth, PostgreSQL, PostgREST dan Edge lokal dengan data latihan. Gerbang dan hak akses produksi tidak berubah. Kode operator lokal tidak ditujukan untuk publik.
- Katalog menggunakan aset yang sudah ada. Ikon amplop, gelembung dan printer membedakan produk tanpa foto. Kandidat aset dan logo kurir yang belum disetujui tetap di luar integrasi.
- Kalkulator memerlukan proxy dan kuota RajaOngkir yang tersedia. Menjalankan proxy saja tidak membuktikan tarif terbaru. Tidak ada panggilan pembayaran dari runner. Checkout, pembayaran dan pembuatan nota baru belum bisa dilakukan lewat toko A5.
- Sebelum melayani pelanggan, verifikasi lingkungan yang disetujui, siapkan autentikasi operator tanpa login otomatis, uji ulang ongkir dan transaksi Sandbox dari awal hingga akhir, lalu minta keputusan pemilik untuk tiap aktivasi. Jangan publikasikan hasil build runner A5.

## Verifikasi berulang

- `flutter test --no-pub --concurrency=4` mencakup regresi konsumen dan Admin. Fokus baru ada di `shop_browse_ux_test.dart`, `shop_cart_ux_test.dart` dan `admin_dashboard_ux_test.dart`.
- `node --test test/shop_local.test.mjs` memeriksa batas rute toko lokal. Setiap startup runner juga memeriksa akses pengguna, isolasi dua keranjang, antrean seller, metrik dan sesi yang dicabut.
- `dart analyze lib test` memisahkan masalah Dart dari perilaku di browser. Periksa juga layar 320 dan 390 piksel, tablet, desktop dan skala teks 200% menggunakan pengujian Flutter.

## Hasil pemeriksaan lokal

Pada kode aplikasi `2f35887`, 304 tes Flutter lulus. Sebanyak 84 tes Node lulus untuk backend dan alat lokal. Analyzer melaporkan 12 informasi tentang enam adapter Web lama, tanpa error atau warning. Build Flutter Web release A5 berjalan dengan aset lokal.

- Di browser 390 × 844, pendaftaran lewat keranjang tamu berhasil dengan akun sintetis. Dua Bubble mailer masing-masing Rp3.500 menghasilkan subtotal Rp7.000. Angka ini hanya bukti katalog latihan saat pengujian.
- Setelah restart dan reload, Home langsung menampilkan dua unit di ikon keranjang. Toko menampilkan lima produk aktif tanpa kartu koleksi kosong. Filter Kemasan menampilkan barang yang sesuai. Pengguna baru bisa membuka Pesanan, Alamat Saya dan formulir seller.
- Di Admin, **Lihat toko** membuka sesi pembeli terpisah. Dasbor menampilkan lima produk aktif, dua stok menipis dan antrean seller kosong. Analitik membuka **Data toko** dengan **Skenario** tidak dipilih.
- Pemeriksaan Supabase lokal mencakup isolasi dua keranjang, sesi dicabut 401, pengguna biasa 403, operator 200, penolakan dan persetujuan seller, serta agregasi dan replay pembayaran dalam transaksi yang dibatalkan. Satu startup sempat mengalami timeout saat regresi paralel. Startup ulang terpisah lulus tanpa menghapus volume.
- Verifikasi tersebut tidak mencakup transaksi Midtrans baru, tarif langsung RajaOngkir, email sungguhan, audit legal usaha atau uji lingkungan publik.
