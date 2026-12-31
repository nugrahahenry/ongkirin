# AD-05 A5 · Review Admin lokal

A5 mengumpulkan bukti QA lokal untuk [keputusan G09](ad05_backend_readiness.md).
Persetujuan pemilik, uji hosted dan aktivasi produksi tetap terbuka.

## Verifikasi seller

1. Jalankan runner di bawah. Buka [Akun seller](http://127.0.0.1:5194/?seller=1).
   Pilih jenis usaha, volume pengiriman bulanan, lalu centang persetujuan dan
   tekan **Kirim pengajuan**. Catat nomor singkat pada layar menunggu.
2. Buka [dasbor](http://127.0.0.1:5194/) di tab lain dan pilih **Verifikasi seller**.
   Muat ulang antrean jika sudah terbuka. Cocokkan nomor, jenis usaha, dan
   volume. **Tolak** perlu alasan. Pemohon dapat memperbaiki data dan mengirim
   ulang. **Setujui** memerlukan konfirmasi bahwa admin sudah memeriksa data.
3. Kembali ke tab pengguna. Status diperiksa saat tab aktif kembali, setiap
   12 detik selama menunggu di layar aktif, atau lewat **Cek status**.
   Pastikan tertulis **Seller terverifikasi**. Tidak perlu melakukan pembayaran.

Ini peninjauan deklarasi usaha secara manual. Identitas memakai akun Auth
yang terkonfirmasi (konfirmasi otomatis khusus A5), tanpa dokumen dan tanpa
verifikasi legalitas usaha. Email, nomor telepon dan alamat tidak masuk antrean.
Satu pemohon dibuat per proses runner. Muat ulang tab memakai akun yang sama
selama runner aktif. Setelah restart, akun baru digunakan dan catatan keputusan
lama tetap ada di volume. Gunakan nomor pengajuan untuk membedakannya.

Formulir yang sama ada di **Akun → Akun seller** pada aplikasi konsumen
bila `ONGKIRIN_SELLER_LOCAL=true`, URL Supabase tepat di loopback A5, dan
pengguna sudah login dengan profil pengguna biasa. Tautan A5 langsung membuka
formulir dengan sesi pemohon terpisah. Hanya runner yang menyediakan sesi
tersebut. Sesi pemohon hanya ada di memori tab, terpisah dari sinkronisasi
Auth antartab milik operator. Jika sesi pemohon berakhir, muat ulang tab
pemohon. Jangan publikasikan server atau meneruskan port ke jaringan lain.

- Edge `seller-applications-v1` memeriksa token Auth lalu memanggil
  `review_seller_v1`. SQL memeriksa sesi aktif dan profil. Hanya operator
  terdaftar di `review_local.seller_reviewers` dengan peran admin bisa
  memuat 25 pengajuan tertua atau memutuskan pengajuan akun lain.
- `STATUS` dan `APPLY` hanya mengakses akun sendiri. Penguncian profil dan
  indeks unik menjaga satu pengajuan tertunda. Pengajuan ulang menyertakan
  referensi keputusan terakhir. `REVIEW` mengunci baris, menyimpan peninjau
  dan waktu keputusan, dan menolak hasil berbeda dengan HTTP 409.
- Persetujuan menambah satu keputusan bertanggal untuk transaksi selanjutnya.
  Penolakan tidak menetapkan klasifikasi pembeli. Pengulangan keputusan
  lama tidak dapat membatalkan pencabutan yang lebih baru. Tidak ada
  perubahan role, stok, pesanan, atau klasifikasi historis.
- `tool/admin-review/sellers.sql` dijalankan melalui soket PostgreSQL A5.
  Tabel privat memakai RLS dan tidak ada grant langsung ke klien.
  Uji otomatis memakai akun terpisah dan membersihkan data skenarionya.
  Sebelum peluncuran, tetapkan standar pembuktian, kebijakan penyimpanan,
  hak peninjau serta prosedur pencabutan dan penanganan keberatan.

## Jalankan

Di komputer baru jalankan `node tool/admin-local.mjs --setup` satu kali
setelah memasang prasyarat. Perintah ini mengunduh hanya image yang belum
tersedia dan SDK yang belum ada, lalu menjalankan `flutter pub get --enforce-lockfile`.
Gunakan `node tool/admin-local.mjs --check` untuk pemeriksaan tanpa instalasi.
Tambahkan `--with-sandbox` ke `--check` untuk memeriksa konfigurasi layanan.
Perintah setup terpisah dari startup sehingga runner biasa tidak mengunduh dependensi.

Dari root repo gunakan `node tool/admin-local.mjs`. Perintah itu menjalankan
Docker Compose khusus `ongkirin-review-a5`, preflight database A1–A4 dan analitik, build
Flutter Web terpisah dari aplikasi konsumen, pengujian akses, lalu Chrome.
Bila server sudah aktif, perintah yang sama membuka kembali panel.
Gunakan `--no-open` untuk menjalankan tanpa membuka Chrome.
Gunakan `node tool/admin-local.mjs --stop` atau Ctrl+C untuk mencabut akses
operator dan menghentikan stack. Volume Docker tetap menyimpan produk dan
perubahan stok. Jalankan ulang setelah mengubah kode.

Prasyarat pada komputer pengembangan Windows

- Node 24, Chrome, Flutter di PATH dan cache pub yang sudah siap untuk repo ini.
- Docker Desktop Linux dengan Compose. Lima image lokal yang dipakai beserta
  versinya tercantum di [composeConfig](../../tool/admin-local-stack.mjs).
  Runner menggunakan `--pull never` dan `--no-pub`.
- Bundle UMD Supabase JS 2.112.3 dari `--setup`, cache pengujian AD-05 atau
  `node_modules/@supabase/supabase-js/dist/umd/supabase.js`. Di komputer lain
  `ONGKIRIN_ADMIN_SDK_UMD` bisa menunjuk file UMD tersebut. Runner memeriksa
  SHA-256 sebelum menjalankan salinan lokal. Cache di `.dart_tool` tidak ikut Git.
- Port 5194 untuk browser dan 56821 untuk gateway harus bebas di loopback.
  Database, Auth, PostgREST dan Edge Admin hanya memakai jaringan Docker internal.
  Mode [checkout Sandbox](shop_admin_ux.md#checkout-sandbox) menambah satu layanan Edge
  terpisah tanpa port publik untuk permintaan tarif dan pembayaran uji.

Saat volume pertama dibuat, runner menyiapkan login teknis Auth dan PostgREST
sebelum memulai layanan. Langkah itu dilewati untuk instalasi yang sudah ada.
Jika container DB terhapus sementara volumenya masih tersimpan, runner berhenti
agar konfigurasi lama dapat dipulihkan. Gunakan `--stop` untuk berhenti secara
normal. Hindari penghapusan volume bila ingin mempertahankan data.

## Batas dan data

Hanya gunakan di komputer pribadi. Setiap orang dengan akses ke komputer ini
dapat membuka sesi demo saat runner aktif. Jangan membagikan port lewat tunnel.
Sesi berasal dari Supabase Auth lokal. Password operator dibuat acak di memori.
Flutter menerima refresh token dari POST satu origin tanpa cache dan tetap
memerlukan ADM-CAP serta izin tiap operasi. Logout menutup sesi itu. Memuat
ulang halaman akan memulai sesi demo baru. Penghentian normal mencabut izin
operator dan sesi. Startup berikutnya juga mencabut operator yang tertinggal.

Semua harga, jumlah, lokasi, ongkir dan peristiwa pembayaran pada fixture
adalah simulasi terisolasi. Data pertama dibuat sekali lewat lima checkout SQL
dan peristiwa uji lokal. Status selesai dan flag review diatur pada fixture
untuk menguji klasifikasi. Inisialisasi fixture tidak memanggil Midtrans atau RajaOngkir.
Cakupan order ditentukan oleh cohort eksplisit. Tidak ada PII pembeli, ekspor,
akses pesanan produksi atau kontrol pelunasan manual.

## Checklist pemilik

1. Tinjau dashboard awal dengan 5 produk aktif, 2 stok menipis, 1 menunggu
   pembayaran, 1 tinjauan. Ambang lokal adalah stok tersedia ≤ 5. Angka katalog
   berubah bila operator mengedit data.
2. Periksa 6 SKU awal dan nama kategori. Tambah draf, sesuaikan stok, edit,
   aktifkan dan arsipkan produk uji. Periksa penolakan bila stok fisik akan
   berada di bawah jumlah reservasi. Jangan gunakan data asli.
3. Filter pesanan dan buka detail. Ada contoh menunggu, diproses, selesai,
   kedaluwarsa dan perlu ditinjau. Riwayat ini hanya bisa dibaca.
4. Periksa toko dan profil sendiri. Di [Analitik](admin_analytics_local.md)
   pilih 7, 30 dan 90 hari. Cocokkan tanggal dan jumlah dengan periode pesanan.
   Periksa keadaan tanpa sampel, lalu coba keluar dan masuk lagi.
5. Hentikan runner lalu jalankan ulang. Pastikan perubahan katalog tersimpan,
   jumlah pesanan tetap lima dan operator sebelumnya sudah tidak dapat dipakai.

Pemeriksaan startup mencakup respons CORS, sesi kosong 401, user 403, admin
200, 12 operasi baca/form, redaksi hasil pesanan dan replay sesi dicabut 401.
Startup tidak menjalankan mutasi katalog berulang. Uji konflik dan idempotensi
terpisah tercatat pada [runner A3](ad05_stock_concurrency_local.mjs).
Jika gagal, tahan aktivasi, hentikan stack A5, simpan volume dan periksa
tahap yang dilaporkan. Jangan jalankan SQL fixture di SQL Editor hosted.

## Bukti A5 pada mesin pengembangan

| Pemeriksaan | Hasil lokal |
| --- | --- |
| Docker Compose dan Supabase | 29 migrasi tercatat, empat preflight lulus, gateway terikat ke 127.0.0.1. Tidak ada port database diterbitkan. |
| Login dan otorisasi | Auth tanpa sesi 401, pengguna biasa 403, admin 200, sesi dicabut 401. Pemeriksaan header origin lulus pada Auth dan Edge. |
| Data demo | 12 operasi baca dan formulir lulus. Setelah stop dan start ulang, cohort tetap 5 pesanan. |
| Stok | SKU demo nonaktif dari 0 ke 1, kiriman kedua menghasilkan `replayed` dengan revisi dan bukti yang sama. Satu audit restock dan satu koreksi kembali ke 0. |
| Flutter | Build Web release lokal lulus, 272 tes lulus dan analyzer bersih untuk empat file Dart yang berubah. |
| Node | 63 tes lulus, termasuk penolakan origin berbeda, path di luar build dan sanitasi error login. |
| Chrome | Dashboard 5/2/1/1, enam SKU dengan nama kategori, filter Diproses, detail lunas simulasi Rp9.500 tanpa kontak, toko demo, profil operator, analitik kosong, Tentang, logout dan login ulang. |

Uji browser memakai Chrome yang terhubung. Mutasi restock diuji lewat Edge
Function, dan alur draf sampai arsip lewat widget test. Validasi visual
pemilik dan pengujian hosted belum dilakukan.
