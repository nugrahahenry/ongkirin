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

## Checkout Sandbox

Jalankan `node tool/admin-local.mjs --with-sandbox` dari root repo dengan Node 24.
Hentikan runner sebelumnya dengan `node tool/admin-local.mjs --stop` saat berganti mode.
Mode ini juga memulai proxy. Gunakan `proxy/.env` lokal yang diabaikan Git dengan
`RAJAONGKIR_API_KEY`, `MIDTRANS_ENVIRONMENT=sandbox` dan `MIDTRANS_SERVER_KEY` Sandbox.
Biarkan server lokal memakai kunci Auth dan database milik stack A5.

1. Buka [toko](http://127.0.0.1:5194/?shop=1). Buat akun uji melalui Akun dan
   pilih **Alamat Saya → Tambah alamat**. Gunakan kontak sintetis. Cari wilayah
   dengan kode pos, misalnya 40135, lalu pilih hasil lengkap dan simpan.
2. Tambah produk tersedia ke keranjang. Pilih **Lanjut checkout**. Asal Gambir
   memakai hasil RajaOngkir 17601. Titik acuan Monas hanya untuk uji rute.
   Pilih tarif yang muncul dan cocokkan subtotal, ongkir dan total. Permintaan
   lokasi, layanan dan quote memakan kuota RajaOngkir. Hentikan bila tarif gagal.
3. Konfirmasi sekali. Periksa nomor pesanan dan total sebelum membuka Midtrans.
   Pastikan domain `app.sandbox.midtrans.com` dan tanda TEST. Hanya gunakan
   [metode uji resmi](https://docs.midtrans.com/docs/testing-payment-on-sandbox).
   Jangan pindai QR atau transfer lewat akun bank sungguhan.
4. Setelah kembali, pilih **Lihat detail pesanan**. Jika tab awal masih terbuka,
   gunakan **Cek status** untuk pesanan yang sama. Jangan buat pesanan ulang.
   Callback hanya memicu verifikasi. Edge meminta status langsung dari Sandbox
   lalu menjalankan rekonsiliasi v2. Runner ini tidak membuka webhook publik
   atau mengubah pengaturan notifikasi merchant Sandbox.
5. Pastikan kartu di **Pesanan** menunjukkan **Diproses**. Di [Admin](http://127.0.0.1:5194/)
   buka ulang **Pesanan** dan periksa **Diproses**, **Lunas**, total dan kurir.
   Stok lokal berkurang ketika pembayaran terverifikasi. Restart mempertahankan data.

Untuk mencocokkan lima transaksi Sandbox lokal terbaru dari PowerShell, jalankan

```powershell
Get-Content -Raw tool/admin-review/audit-checkout.sql | docker exec -i ongkirin-review-a5-db-1 psql -X -U postgres -d postgres -v ON_ERROR_STOP=1
```

Pada pesanan sukses, `applied_success` bernilai satu, `terminal_paid`, `claim_closed`
dan `in_admin` benar. Jumlah pesanan, reservasi terpakai dan klaim terpakai harus sama.
Hasil kosong berarti belum ada transaksi dari asal khusus ini.

## Pengiriman dan konfirmasi penerimaan

Gunakan satu volume A5 dan dua tab di browser yang sama. Untuk pesanan baru
ikuti langkah Checkout Sandbox di atas. Pesanan yang sudah dibayar di volume
ini tetap dapat diselesaikan tanpa membuat transaksi lagi.

1. Di [Admin](http://127.0.0.1:5194/), buka **Pesanan → Lihat detail**.
   Cocokkan nomor nota dan total. Pada pesanan **Diproses** yang memenuhi
   syarat, klik **Tandai dikirim**. Masukkan nomor resi dari kurir bila
   tersedia, periksa kembali lalu pilih **Ya, sudah dikirim**.
2. Di [Toko](http://127.0.0.1:5194/?shop=1), masuk sebagai pembeli asli.
   Buka **Pesanan → Diproses & dikirim**. Buka nota yang sama, periksa isi
   pesanan lalu pilih **Konfirmasi penerimaan → Ya, selesaikan pesanan**.
3. Pesanan langsung menjadi **Selesai**. Cek filter **Selesai** di kedua
   tab. Jika tab lama belum menampilkan perubahan, gunakan **Muat ulang**
   di Admin atau **Perbarui pengiriman** di detail.

Hanya runner A5 yang membuka `ONGKIRIN_FULFILLMENT_LOCAL`. Endpoint
`order-fulfillment-v1` menerima operasi sesuai tujuan dan sesi. Admin memerlukan
izin detail dan izin pengiriman terpisah. Pembeli hanya bisa membaca dan
mengonfirmasi miliknya. Tidak ada aksi Admin yang melewati konfirmasi pembeli.
Pesanan contoh awal di luar kelompok checkout terdaftar tetap hanya-baca.

Server memeriksa sesi, pemilik, bukti pembayaran terminal, nominal, reservasi,
klaim keranjang dan tanda tinjauan sebelum mengubah status. Aksi dicatat satu
kali per pesanan dan jenis aksi. Waktu berasal dari server. Tidak ada pembuatan
resi, pelacakan, pemesanan kurir, pencairan dana atau pemotongan stok tambahan.
Audit checkout di atas menyertakan `shipped_by_operator` dan `received_by_owner`.
Pasangan hasil yang diharapkan adalah 0/0 saat Diproses, 1/0 saat Dikirim
dan 1/1 saat Selesai. Skenario negatif di `tool/admin-review/fulfillment-scenario.sql`
berjalan saat startup dan diakhiri dengan rollback.

### Resi dan riwayat pengiriman

Resi bersifat opsional saat pengiriman. Jika belum ada, Admin bisa membuka
kembali pesanan **Dikirim** lalu memilih **Tambahkan resi** sebelum pembeli
mengonfirmasi. Tidak ada nomor otomatis. Gunakan 4–40 huruf atau angka
dengan tanda hubung hanya di tengah. Huruf menjadi kapital dan nol di depan
dipertahankan. Server menolak penggantian resi, pemakaian nomor sama pada
pesanan lain di kurir yang sama, dan penambahan setelah pesanan selesai.

Riwayat detail menampilkan pembuatan nota, pembayaran terverifikasi,
pengiriman, penambahan resi susulan dan penerimaan sesuai waktu di server.
Pembeli dapat menyeleksi resi untuk menyalinnya. Nomor dan pengiriman
berasal dari input operator. Verifikasi nomor atau posisi paket oleh kurir
belum tersedia.

### Notifikasi dalam aplikasi

- Pembeli masuk melalui lonceng Home atau **Akun → Notifikasi**. Operator
  membuka lonceng di **Pesanan → Aktivitas pengiriman**.
- Pilih **Semua** atau **Belum dibaca**. Membuka satu item menandai hanya
  kejadian tersebut untuk akun itu dan membuka detail nota terkait.
- Lonceng memeriksa jumlah baru tiap 30 detik saat halaman aktif dan saat
  kembali ke tab. Gunakan tombol perbarui untuk mengambil daftar terbaru.
  Tidak ada push browser, email, notifikasi sistem atau pelacakan eksternal.
- Hak akses diverifikasi per sesi. Operator sementara runner diganti saat
  restart, sehingga status baca operator sebelumnya tidak diambil alih.

| Operasi | Masukan selain operation | Hasil |
| --- | --- | --- |
| ADM-FULFILLMENT, SHOP-FULFILLMENT | order_id | Status dan waktu pada detail, resi bila ada |
| ADM-SHIP | order_id, awb opsional | Pengiriman dan resi dalam satu transaksi |
| ADM-RESI | order_id, awb wajib | Resi susulan untuk pesanan Dikirim |
| SHOP-RECEIVE | order_id | Penerimaan sekaligus penyelesaian |
| ADM-INBOX, SHOP-INBOX | unread boolean, opsional pasangan order_id dan kind | Maksimal 20 item, has_more dan unread_count |
| ADM-READ, SHOP-READ | order_id dan kind | Penanda baca idempoten untuk pembaca saat ini |

Daftar hanya memuat kejadian checkout A5 terdaftar dan terverifikasi.
Kursor menggunakan kejadian terakhir dari halaman sebelumnya. Nomor resi,
identitas pembeli dan identitas transaksi pembayaran tidak masuk dalam feed.
Kejadian `processing`, `shipped`, `waybill` atau `completed` disusun dari
catatan transaksi. Resi saat kirim tidak menghasilkan notifikasi ganda.

## Pembatalan pesanan dan pengembalian stok

Gunakan [Toko](http://127.0.0.1:5194/?shop=1) dan [Admin](http://127.0.0.1:5194/)
di runner A5 yang sama. Di **Pesanan**, cocokkan nomor nota sebelum memilih tindakan.
Pesanan di luar kelompok checkout A5 yang terverifikasi tetap hanya-baca.

| Kondisi saat server memeriksa | Tindakan di detail pesanan | Dampak |
| --- | --- | --- |
| Belum dibayar, sesi belum pernah dimulai | Pembeli atau Admin memilih **Batalkan pesanan** | Reservasi dilepas, stok fisik tetap, keranjang tetap, nota ditutup |
| Sesi sudah dimulai atau ada jejak pembayaran | Periksa status pembayaran | Tidak ada pelepasan stok manual. Penolakan satu percobaan bayar tidak menutup seluruh sesi |
| Lunas, masih Diproses | Pembeli memilih **Ajukan pembatalan** satu kali | Pengiriman ditahan, stok belum berubah |
| Pengajuan terbuka | Admin membuka notifikasi atau detail lalu memilih **Tolak pembatalan** | Stok tetap dan paket dapat dikirim |
| Pengajuan terbuka, paket belum diserahkan | Admin memeriksa bukti dan memilih **Setujui pembatalan** | Pesanan Dibatalkan, stok fisik kembali satu kali dan seluruh tagihan masuk ke Saldo Ongkirin |
| Dikirim, Selesai, ditandai untuk tinjauan atau bukti tidak cocok | Tidak ada tindakan pembatalan | Tidak ada perubahan stok |

Konfirmasi pembatalan bersifat permanen. Gunakan pesanan terpisah untuk uji persetujuan
dan penolakan. Perbarui detail ketika berpindah tab. Notifikasi mengikuti pengajuan
dan keputusan. Nota dan pembayaran awal tetap tercatat lunas. Bukti saldo masuk
adalah entri kredit di buku saldo pembeli. Tidak ada refund melalui Midtrans.

### Komplain, bukti dan saldo belanja

1. Dari detail pesanan yang sudah dibayar, gunakan **Ajukan pembatalan** sebelum pengiriman
   atau **Ajukan komplain** setelah pengiriman. Pilih satu alasan, tulis 10 kata atau lebih
   (maksimal 800 karakter) dan pilih satu foto JPG/PNG maksimal 4 MB. Gunakan data sintetis.
   Untuk paket yang belum tiba, lampirkan tangkapan layar tanpa alamat atau nomor resi.
   Setelah pembeli mengonfirmasi penerimaan, alasan paket belum datang tidak tersedia.
2. Di **Pesanan → Komplain dan refund**, operator membuka invoice dan memeriksa bukti.
   Operator dapat mengusulkan pemeriksaan pengiriman atau isi paket. Pembeli memilih
   **Masih bermasalah** untuk meminta peninjauan ulang atau **Terima solusi** untuk menutup
   komplain tanpa kredit. Penerimaan barang tetap memerlukan tindakan terpisah.
3. **Setujui refund penuh** memasukkan total pesanan beserta ongkir ke saldo pembeli sekali.
   Barang yang sudah dikirim tidak otomatis masuk stok. Status pengiriman asli dipertahankan.
   Riwayat tindakan dan waktu kredit terlihat di detail pesanan, termasuk melalui
   **Riwayat refund** di Admin. Kredit lama tidak direka dari riwayat pembatalan.
4. Buka **Akun → Saldo Ongkirin** untuk melihat saldo dan maksimal 50 aktivitas terakhir.
   Pilih **Refund** untuk memfilter kredit. Saat checkout baru, saldo dapat membayar
   seluruh tagihan sebelum sesi Snap dimulai. Jika saldo kurang, gunakan Midtrans Sandbox.
   Tidak ada pembayaran gabungan, isi ulang, transfer, pencairan, atau refund sebagian.

Foto diproses ulang menjadi JPEG maksimal 384 KiB oleh browser. Foto dan deskripsi
disimpan privat di volume PostgreSQL lokal. Hanya pemilik dan operator purnajual
yang berwenang dapat meminta bukti pesanan. Jangan masukkan data pribadi ke dalam foto.
Daftar dan notifikasi tidak memuat foto, deskripsi, ID pembayaran atau kontak.
Sebelum rollout diperlukan kebijakan retensi dan penghapusan bukti, pemeriksaan
isi foto, keputusan bisnis atas saldo tertutup, serta rekonsiliasi akuntansi terpisah.

### Batas teknis A5

- `order-fulfillment-v1` menerima hanya `operation` dan `order_id` untuk
  `SHOP-CANCEL` / `ADM-CANCEL` sebelum pembayaran serta `ADM-APPROVE` / `ADM-DECLINE` untuk operator.
  `SHOP-REQUEST` dan `SHOP-ISSUE` mewajibkan `reason`, `description` dan `photo`.
  Server menentukan aktor, status, produk dan kuantitas dari sesi dan data terkunci.
- `review_support_v1` memakai revisi untuk menolak keputusan yang sudah kedaluwarsa.
  `review_store_v1` mengunci pesanan sebelum debit dan mencocokkan total. Kredit dan
  debit masing-masing unik per pesanan. Pembayaran saldo memakai provider internal
  `ongkirin_balance`. Peristiwa Midtrans tidak dibuat untuk pembayaran tersebut.
  `support-scenario.sql` menguji hak akses, duplikasi, pembacaan bukti, konflik,
  pelepasan dan konsumsi stok serta alur belanja ulang di transaksi yang dibatalkan.
- `review_local.cancellations` mencatat satu keputusan per pesanan beserta
  `refund_required` sebagai penanda historis pembatalan lunas. Status kredit berasal
  dari `review_local.wallet_entries`. `review_local.cancellation_lines` menyimpan jumlah dan stok
  sebelum tindakan per produk. Bukti konsumsi reservasi pembelian lunas tidak ditulis ulang.
  Penanda `orders.local_cancelled_at` hanya tersedia di A5. Pembacaan Admin memeriksa
  keputusan sebelum memfilter dan membagi halaman.
- Jalankan `node tool/admin-local.mjs --with-sandbox --no-open` saat runner berhenti.
  Skenario otomatis `tool/admin-review/cancellation-scenario.sql` memakai data
  sintetis A5 dan `ROLLBACK`. Pengujian tidak memerlukan pembayaran baru.
  Sebelum mempertimbangkan rollout, tentukan proses verifikasi pengembalian dana,
  izin operator dan migrasi terpisah untuk lingkungan tujuan.

### Bukti uji purnajual lokal

Backend `19bb065` dan Flutter `e542386` diuji dengan runner A5 yang sama.

| Pemeriksaan | Hasil |
| --- | --- |
| `node --test` | 98 lulus, termasuk batas ukuran foto, penolakan EXIF dan respons untuk pesanan yang salah |
| `flutter test --no-pub --reporter expanded --concurrency=4` | 338 lulus, termasuk pengajuan di 320 px dengan skala teks 200%, filter refund dan pilihan pembayaran |
| `dart analyze lib test` | 0 error, 0 warning, 12 info pada adapter Web lama |
| Runner A5 dan Supabase Auth/Edge lokal | Antrean operator 200, pengguna biasa 403, sesi dicabut 401. Saldo pemilik 200, Admin 403 dan tanpa sesi 401 |
| SQL lokal dengan rollback | Pengajuan tanpa foto dan deskripsi sembilan kata ditolak. Uji isolasi pemilik, usulan solusi, pembukaan ulang, persetujuan berulang, saldo kurang, sesi Snap aktif, debit ulang dan pengiriman pesanan saldo lulus |
| Build Web lokal | Admin, toko dan bundle Web merespons HTTP 200. Tidak ada pengembalian dana eksternal |

### Refund dan belanja ulang di Chrome

Jalankan dua perintah berikut secara berurutan dari root repo. Gunakan Chrome,
Flutter dengan cache Web yang sudah siap, Docker Linux dan image serta SDK
Supabase lokal yang sama dengan A5. Kedua perintah menggunakan port sementara.

```powershell
node tool/refund-chrome.mjs
node tool/refund-e2e.mjs
```

Runner pertama menjalankan 18 tes widget di platform Chrome. Pada Windows,
server pengujian Flutter mengembalikan 404 untuk JS dan WASM CanvasKit.
Runner menyalin empat file dari cache SDK ke `test/canvaskit` selama pengujian
dan membersihkannya setelah proses Flutter berakhir. Folder yang sudah ada
tidak ditimpa. Jangan jalankan kedua perintah bersamaan.

Runner kedua menjalankan satu skenario Chrome pada 390 × 844 dengan Supabase
lokal terpisah. Tiga akun sementara dibuat melalui GoTrue. Runner meneruskan
operasi yang diizinkan ke Edge lokal dengan sesi sesuai peran. Browser memakai
komponen Flutter dan repository aplikasi. Skenario membuka tiap layar secara
langsung dan memberikan berkas PNG sintetis ke pemroses foto setelah klik
**Pilih foto**. Dialog berkas Windows, navigasi antarlayar dan formulir login
tidak tercakup. Tarif, produk dan saldo awal adalah fixture khusus tes.
Kedua pesanan melewati `commit_checkout_v2`. Volume uji dibuang setelah selesai.

| Langkah | Bukti dari Chrome dan Supabase lokal |
| --- | --- |
| Pesanan dikirim | Saldo awal Rp9.500 habis untuk pembelian pertama, lalu Admin menandai barang dikirim |
| Unggah dan tinjau | JPEG keluaran Chrome sebelumnya memuat APP2 dan menghasilkan 422. Setelah metadata dibersihkan, `SHOP-ISSUE` merespons 200. Foto yang diterima Admin identik dengan byte unggahan |
| Otorisasi | Pembeli lain mendapat 404 saat meminta foto, pembeli biasa mendapat 403 saat meminta antrean Admin |
| Setujui dan cek riwayat | Satu kredit Rp9.500. Invoice yang sama muncul di riwayat Admin dan filter Refund pembeli |
| Belanja ulang | Pembayaran dengan saldo Rp8.500 berhasil. Pesanan kedua lunas dan Diproses. Saldo akhir Rp1.000 |
| Audit dan pengulangan | Dua pengulangan paralel setelah persetujuan dan setelah pembayaran tetap menghasilkan satu kredit dan dua debit total. Dua reservasi dikonsumsi, stok akhir masing-masing empat, tanpa stok tertahan atau event Midtrans |

Skenario ini menguji saldo internal. Tidak ada permintaan ke RajaOngkir,
Midtrans, atau Supabase hosted. Data tes tidak muncul di toko A5 persisten.

Regresi setelah perbaikan unggah di `3db3e39` mencatat 340 tes lulus lewat
`flutter test --no-pub --reporter expanded --concurrency=3` dan 98 tes lulus
lewat `node --test`. Analyzer pada file Dart yang berubah tidak menemukan
masalah. Analisis `lib test` masih menghasilkan 12 info pada adapter Web lama.

### Uji langsung pemilih berkas Windows

Jalankan `node tool/refund-e2e.mjs --interactive` dari root repo, lalu buka
URL loopback yang dicetak di Chrome. Perintah membangun target Flutter di
`test/refund_review.dart` dan menyiapkan Supabase sementara. Gunakan file uji
tanpa informasi pribadi. Semua peran pada layar ini adalah akun sekali pakai.
Tombol perpindahan peran hanya ada di target uji, di luar bundle aplikasi.

1. Klik **Ajukan komplain** dan pilih **Barang rusak atau kemasan bocor**.
   Tulis minimal sepuluh kata, klik **Pilih foto**, pilih PNG/JPG dari disk,
   cek pratinjau, lalu klik **Kirim komplain**.
2. Buka **Admin** dan pilih invoice tadi. Klik **Setujui refund penuh**,
   cocokkan bukti sebelum **Konfirmasi**, lalu kembali ke pembeli.
3. Periksa **Saldo**. Kembali, klik **Belanja lagi** dan bayar Rp8.500
   dengan saldo. Periksa mutasi di **Saldo** setelah pembayaran.
4. Klik **Audit akhir** untuk memeriksa duplikasi, reservasi dan pembayaran
   di PostgreSQL. Proses berhenti setelah lulus atau setelah 15 menit.
   Skenario baru memerlukan proses baru.

Di Chrome Windows, PNG `assets/feature_icons/ic-feature-packing-128.png`
dipilih melalui dialog Open asli. Tombol kirim masih nonaktif saat keterangan
sudah 13 kata tetapi file belum dipilih. Pratinjau dan bukti Admin cocok.
`SHOP-ISSUE`, `ADM-PROOF`, `ADM-SUPPORT` dan `SHOP-PAY-BALANCE` merespons 200.
Halaman pembeli menampilkan kredit Rp9.500, debit kedua Rp8.500 dan saldo
akhir Rp1.000. Audit memverifikasi status pesanan kedua `paid/processing`.
Perpindahan akun dan penyiapan keranjang memakai runner lokal. Pengujian
ini tidak mencakup login manual, pencarian tarif atau pembayaran eksternal.

### Bukti uji pembatalan

Backend `de44161` dan Flutter `07b18c5` diuji di A5. Sebanyak 329 tes Flutter
dan 94 tes Node lulus. Uji widget mencakup konfirmasi kedua peran pada 320 × 760
dengan skala teks 200%. Build Web release dan pemeriksaan Auth, Edge, peran serta
sesi dicabut pada runner lokal lulus.

- Pada skenario SQL, permintaan yang sama diulang dan pembayaran susulan
  direkonsiliasi setelah persetujuan. Hanya satu pergerakan stok per produk.
  Jalur penolakan mempertahankan stok dan mengizinkan pengiriman kembali.
- Dalam uji terpisah dengan dua koneksi, transaksi pembatalan yang belum ditutup
  membuat `claim_payment_session` menunggu hingga batas waktu penguncian.
  Setelah rollback, pembuatan sesi di transaksi uji berikutnya kembali diizinkan.
  Semua transaksi uji tersebut diakhiri dengan rollback.
- Di browser, pembeli membuka dan menutup dialog pada pesanan Rp16.500 tanpa
  mengirim pengajuan. Admin masih melihat **Tandai dikirim**. Pemeriksaan basis
  data setelahnya menunjukkan pesanan masih Diproses, stok 3 dan reservasi aktif 0.
  Skenario keputusan akhir diuji di SQL dan widget, tanpa membatalkan pesanan browser.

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
- Kalkulator memerlukan proxy dan kuota RajaOngkir. Runner standar dan mode `--with-proxy` tetap menutup pembayaran. Mode `--with-sandbox` mengaktifkan checkout lokal secara eksplisit.
- Sebelum melayani pelanggan, verifikasi lingkungan yang disetujui, siapkan autentikasi operator tanpa login otomatis, uji ulang ongkir dan transaksi Sandbox dari awal hingga akhir, lalu minta keputusan pemilik untuk tiap aktivasi. Jangan publikasikan hasil build runner A5.

## Verifikasi berulang

- `flutter test --no-pub --concurrency=4` mencakup regresi konsumen dan Admin. Fokus baru ada di `shop_browse_ux_test.dart`, `shop_cart_ux_test.dart` dan `admin_dashboard_ux_test.dart`.
- `node --test test/shop_local.test.mjs` memeriksa batas rute toko lokal. Setiap startup runner juga memeriksa akses pengguna, isolasi dua keranjang, antrean seller, metrik dan sesi yang dicabut.
- `dart analyze lib test` memisahkan masalah Dart dari perilaku di browser. Periksa juga layar 320 dan 390 piksel, tablet, desktop dan skala teks 200% menggunakan pengujian Flutter.

## Hasil checkout lokal

Pada stack A5 dengan `01709c8`, pembeli sintetis mendaftar di Flutter Web,
memilih wilayah Dago, Coblong 40135 dari RajaOngkir, lalu menyimpan alamat
utama. Pencarian layanan dari Gambir mengembalikan 32 pilihan. Midtrans
Sandbox menampilkan sukses untuk Bubble wrap. Callback mengarah ke toko.
Saat itu kartu riwayat masih tertinggal dan tombol detail kembali ke Home.

Setelah perubahan `b981c0d` dan restart pada volume yang sama, membuka kembali
callback pertama menampilkan invoice yang benar. Tombol detail membuka
pesanan Diproses. Pembeli yang sama membuat pesanan kedua, memeriksa status
sebelum membayar, lalu membayar di halaman TEST. Verifikasi ulang melalui
**Cek status** pada tab awal juga membuka halaman sukses untuk invoice kedua.
Kedua kartu riwayat menampilkan **Diproses** tanpa hard refresh. Admin
menampilkan **Diproses** dan **Lunas** pada kedua baris.

| Produk | Berat termasuk kemasan | Kurir | Subtotal | Ongkir dari quote | Total | Stok tersedia sebelum → sesudah |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| Bubble wrap × 1 | 110 g | JNE REG | Rp4.500 | Rp12.000 | Rp16.500 | 4 → 3 |
| Lakban bening × 1 | 90 g | SiCepat REG | Rp6.000 | Rp11.000 | Rp17.000 | 8 → 7 |

Angka di atas hanya berlaku pada waktu pengujian. Audit PostgreSQL untuk
masing-masing pesanan menunjukkan satu event sukses diterapkan, sesi terminal
sesuai transaksi yang dibayar, satu unit reservasi dan klaim terpakai, klaim
ditutup, tanpa tanda tinjauan pengiriman. Kedua pesanan terdaftar di Admin.
Flutter 310/310 dan Node 87/87 lulus. Build Web release dan preflight A5
lulus. Analyzer mencatat 12 info dari enam adapter Web lama.
Uji ini memakai browser dalam aplikasi dan status API Midtrans Sandbox.
Pengantaran webhook publik, pembayaran nyata dan pengiriman fisik di luar cakupan.

## Bukti pengiriman pada A5

Pengujian di browser dengan build lokal `990c9b3` memakai dua pesanan dari
sesi Sandbox sebelumnya. Tidak ada transaksi pembayaran atau pengiriman
fisik baru. Katalog dan kedua nota terbaca setelah memuat ulang aplikasi.

| Pesanan | Awal | Setelah Admin | Setelah pembeli | Stok awal → akhir | Kirim / terima |
| --- | --- | --- | --- | ---: | ---: |
| Lakban bening Rp17.000 | Diproses | Dikirim | Selesai | 7 → 7 | 1 / 1 |
| Bubble wrap Rp16.500 | Diproses | Diproses | Diproses | 3 → 3 | 0 / 0 |

Untuk Lakban, detail pembeli belum menawarkan konfirmasi sebelum Admin
bertindak. Sesudah memperbarui detail di tab lain, tombol tersedia dan
konfirmasi pembeli langsung menutup pesanan. Filter Selesai pada kedua
tampilan memuat nota yang sama. Kedua pesanan tetap lunas dengan masing-masing
satu event pembayaran diterapkan, satu unit reservasi dan klaim terpakai,
serta nol stok tertahan. Dua pemanggilan ulang paralel pada pesanan selesai
melalui RPC lokal mengembalikan `completed` di kedua transaksi yang di-rollback.

Riwayat diperbarui saat kembali ke tab atau melalui kontrol muat ulang.
Tidak ada langganan Realtime. Pengujian dua tab menggunakan tombol perbarui
di detail untuk mengambil perubahan dari tab lainnya.

Pada build lokal dengan perubahan Flutter `41affe3`, kedua akun melihat
empat notifikasi. Pembeli membuka **Selesai** dan menyisakan tiga notifikasi
belum dibaca. Admin masih melihat empat sampai membuka **Dikirim**, lalu
tersisa tiga. Keduanya membuka nota Lakban yang sama. Pada pesanan Bubble
wrap, Admin membuka dialog pengiriman lalu membatalkannya. Status tetap
Diproses tanpa nomor resi tersimpan.

Pengujian widget mencakup layar 320 × 760 dengan skala teks 200%.
Skenario SQL lokal menguji resi saat pengiriman dan susulan, pengulangan
permintaan, serta konflik nomor di kurir yang sama. Konflik mempertahankan
status Diproses tanpa menulis resi, kejadian atau notifikasi pengiriman.
Seluruh data skenario SQL dibatalkan dengan `ROLLBACK`.

## Hasil pemeriksaan lokal sebelum mode Sandbox

Pada kode aplikasi `2f35887`, 304 tes Flutter lulus. Sebanyak 84 tes Node lulus untuk backend dan alat lokal. Analyzer melaporkan 12 informasi tentang enam adapter Web lama, tanpa error atau warning. Build Flutter Web release A5 berjalan dengan aset lokal.

- Di browser 390 × 844, pendaftaran lewat keranjang tamu berhasil dengan akun sintetis. Dua Bubble mailer masing-masing Rp3.500 menghasilkan subtotal Rp7.000. Angka ini hanya bukti katalog latihan saat pengujian.
- Setelah restart dan reload, Home langsung menampilkan dua unit di ikon keranjang. Toko menampilkan lima produk aktif tanpa kartu koleksi kosong. Filter Kemasan menampilkan barang yang sesuai. Pengguna baru bisa membuka Pesanan, Alamat Saya dan formulir seller.
- Di Admin, **Lihat toko** membuka sesi pembeli terpisah. Dasbor menampilkan lima produk aktif, dua stok menipis dan antrean seller kosong. Analitik membuka **Data toko** dengan **Skenario** tidak dipilih.
- Pemeriksaan Supabase lokal mencakup isolasi dua keranjang, sesi dicabut 401, pengguna biasa 403, operator 200, penolakan dan persetujuan seller, serta agregasi dan replay pembayaran dalam transaksi yang dibatalkan. Satu startup sempat mengalami timeout saat regresi paralel. Startup ulang terpisah lulus tanpa menghapus volume.
- Verifikasi tersebut tidak mencakup transaksi Midtrans baru, tarif langsung RajaOngkir, email sungguhan, audit legal usaha atau uji lingkungan publik.
