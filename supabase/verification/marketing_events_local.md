# Perjalanan belanja dan koleksi editorial

## Review

Mulai dari root repo dengan `node tool/admin-local.mjs`. Buka **Analitik**.
Untuk mempertahankan telemetri proxy tambahkan `--with-proxy`. Saat berganti
build, hentikan proses lama dengan `node tool/admin-local.mjs --stop` dahulu.
Lihat [prasyarat A5](ad05_a5_local_review.md).

**Data toko** mengikuti tanggal laporan. Jendela 7, 30 atau 90 hari berhenti
tepat pada awal hari UTC ini. Hanya sesi yang terekam yang dihitung. Tidak ada
pengisian mundur untuk hari sebelum collector aktif dan tidak ada inferensi
klik dari pesanan lama. Aktivitas hari ini baru masuk besok UTC. Data sedikit
atau belum tersedia menghasilkan pesan kosong. Filter tanggal tidak
mengubah contoh.

**Skenario** adalah jalur terpisah untuk meninjau grafik saat data toko belum
cukup. Runner menjalankan 60 kunjungan sintetis melalui fungsi pencatat yang
sama, termasuk pengiriman ganda dan urutan yang salah. Sebanyak 41 mencapai
detail, 25 berhasil menambah barang, dan 12 melewati checkout serta
rekonsiliasi SQL dengan event pembayaran sintetis. Frekuensi empat koleksi
dalam urutan kontrak adalah 38, 17, 25 dan 12. Uji menggunakan hari virtual
tertutup untuk memeriksa hasil hari ini. Semua perubahan transaksi di
[latihan SQL](../../tool/admin-review/marketing-scenario.sql) di-rollback.
Hanya agregat disimpan di `review_local.scenario_report`. Tidak ada
panggilan Midtrans atau pesanan tambahan pada laporan A5.

Jika minimal satu grafik toko tersedia, panel mengutamakan
Data toko. Jika keempatnya tidak tersedia dan ada contoh, panel mengutamakan
Skenario. Kartu penjualan dan pembayaran selalu memakai laporan toko.
Kolom contoh tetap terpisah dalam DTO dan tidak mengisi agregat aktif.

## Kurir per kota dan pembelian ulang seller

Di **Analitik → Aktivitas belanja**, pemilih sumber berlaku untuk empat grafik.
[Agregasi pesanan](../../tool/admin-review/commerce.sql) berjalan saat
`review_local.read_report` sudah memverifikasi sesi operator, izin
`ADM-ANALYTICS-MARKETING` dan periode. Hanya cohort eksplisit A5 yang
masuk. SQL memakai waktu event applied pertama untuk transaksi terakhir yang
cocok dengan invoice, nominal, sesi terminal dan status lunas. Order dalam
review dan duplikasi event tidak berkontribusi. Tidak ada input dari Flutter
untuk menetapkan kota, kategori stok atau status seller.

- **Kurir per kota** menghitung satu pesanan per kombinasi kota asal, tujuan
  dan kurir. ID lokasi dan kode kurir pada pesanan harus cocok dengan quote.
  Kode kota diambil dari bukti terpisah per pesanan. Satu kota tanpa bukti,
  kurir di luar daftar, atau rute dengan kurang dari 10 pembeli berbeda
  menyembunyikan seluruh distribusi sebelum pemilihan lima teratas.
  Jika jumlah seri, urutkan menurut asal, tujuan lalu kode kurir. Skala
  grafik memakai jumlah tertinggi karena lima teratas bisa hanya sebagian
  dari total pesanan. Label memakai [referensi kabupaten/kota BPS](https://sirusa.web.bps.go.id/metadata/variabel/d4636499-9582-eb8e-8cdd-1b6a09cfb1c9).
  Wilayah di luar kamus tampil dengan kode. Kode BPS berbeda dari ID lokasi RajaOngkir.
- **Pembelian ulang seller** menghitung penjual unik sejak pembelian
  kategori stok pertama yang memenuhi syarat di seluruh riwayat cohort.
  Jendela pembelian pertama digeser 30 hari penuh ke belakang dari rentang
  laporan. Pembelian kedua harus lunas di kategori yang sama, pada order
  berbeda setelah pembelian pertama hingga tepat 720 jam kemudian. Penjual
  dihitung sekali walaupun kembali berkali-kali. Setidaknya 10 orang harus
  kembali dan 10 tidak kembali. Klasifikasi yang belum lengkap menghasilkan
  `null`, termasuk bila riwayat sebelum periode tidak bisa diklasifikasi.
- **Batas sumber**. Tabel privat `review_local.order_evidence` menyimpan
  kode kota dan klasifikasi saat pembelian per order. RLS aktif tanpa
  policy dan tanpa akses tabel dari role API. Kategori kosong berarti
  sudah ditinjau tetapi tidak ada kategori yang memenuhi syarat.
  Tidak ada klasifikasi berdasarkan nama, alamat, role admin, atau kategori
  produk terkini. Lima fixture awal memakai kurir sintetis dan tidak memiliki
  ID tujuan pada alamat. Kartu penjualan mempertahankan histori awal.
  Grafik rute dan retensi hanya mencakup checkout sejak pendaftaran toko.

### Referensi privat A5

1. Jalankan `node tool/admin-local.mjs --with-proxy`. Runner mendaftarkan
   toko A5-LOCAL yang sudah disetujui. Trigger lokal membaca checkout baru
   setelah E3 mengunci produk dan menyimpan semua item. Perlu kecocokan
   toko, persetujuan alamat fasilitas, akun, quote dan request. ID asal
   dan tujuan juga harus sama dengan lokasi toko serta alamat milik pembeli
   saat checkout. Bila pencatatan gagal, checkout tetap berjalan dan
   PostgreSQL memberi peringatan `A5_ORDER_CAPTURE_FAILED` dengan SQLSTATE.
2. Saat proxy menerima respons sukses [pencarian domestik RajaOngkir](https://www.rajaongkir.com/docs/shipping-cost/endpoint-rajaongkir-for-search-base/search-destination-rajaongkir),
   [kamus lokal](../../proxy/city-reference.mjs) mencocokkan provinsi dan
   kabupaten/kota untuk 35 wilayah di Jawa. Contohnya, Bandung tanpa jenis
   wilayah tetap tidak dikenal. Nama dengan penanda Kota Bandung atau
   Kabupaten Bandung dapat dibedakan. Proses induk menerima hanya pasangan
   ID lokasi dan kode BPS, tanpa timestamp, sesi atau teks pencarian. Batch
   dikirim tiap lima detik. Tidak ada pencarian tambahan. ID yang memetakan
   ke dua kode masuk karantina sampai ditinjau. Pemetaan terlambat dapat
   melengkapi pesanan yang lolos pemeriksaan pasangan ID saat checkout.
3. Klasifikasi akun berasal dari keputusan terverifikasi per akun di
   [registri privat](../../tool/admin-review/order-sources.sql). Keputusan
   terakhir yang efektif saat checkout menentukan status seller. Keputusan
   baru dengan waktu berbeda dapat mencabut status untuk pembelian berikutnya.
   Status yang sudah diketahui tersimpan pada order. Keputusan yang datang
   terlambat hanya melengkapi status yang belum diketahui. Akun tanpa
   keputusan tetap tidak dikenal. Role Auth dan hak akses tidak berubah.
4. Kategori restock lokal mencakup kemasan, pelindung, perekat dan label
   branding. Alat seller, gift hampers dan bundling dikecualikan.
   Kategori baru perlu ditinjau. Daftar kategori dari SKU tersimpan pada
   saat checkout, sehingga edit katalog tidak memindahkan pembelian lama.
5. Pilih **Data toko** dan **Muat ulang analitik**. Transaksi hari ini
   baru dapat masuk setelah pergantian hari UTC. Syarat jumlah pembeli
   dan periode pengamatan tetap berlaku. Tidak ada pemberian status
   seller otomatis dari perilaku belanja.

#### Impor referensi terverifikasi

Simpan berkas JSON privat di luar Git. Gunakan UUID akun A5 lokal,
tanpa email, nomor telepon, koordinat, nama, password atau token.
Objek dapat berisi satu atau kedua array berikut, maksimal 5.000 baris.

| Array | Field wajib per baris |
|---|---|
| `accounts` | `account` UUID, `classification` bernilai `seller` atau `consumer`, `effective_at` UTC dalam format `YYYY-MM-DDTHH:mm:ssZ` sesuai bukti, tidak di masa depan |
| `cities` | `location_id` integer dari pencarian domestik, `city_code` string empat digit dari referensi BPS yang sudah diverifikasi pemilik |

Jangan menetapkan kota pada ID sintetis atau menebak tanggal mulai seller.
Cek isi berkas yang sudah disetujui melalui stdin. Contoh PowerShell berikut
menggunakan nama berkas pilihan di direktori pengguna.

```powershell
Get-Content -Raw "$HOME/ongkirin-a5-private.json" | node tool/admin-review/import-commerce.mjs --check
```

Mode `--check` menguji transaksi lalu rollback. Untuk menyimpan hanya di A5,
ganti dengan `--apply-local` setelah verifikasi. Pengulangan identik aman.
Konflik pada akun dan waktu yang sama, referensi bertentangan, akun yang
tidak ada, dan field tak dikenal membatalkan seluruh batch. Impor ini tidak
mengubah profil, pembayaran, pesanan atau konfigurasi produksi. Persetujuan
owner untuk sumber, klasifikasi dan kebijakan retensi hosted tetap diperlukan.

[Skenario pesanan](../../tool/admin-review/commerce-scenario.sql) terpisah
dari contoh 60 kunjungan. Runner memanggil checkout dan rekonsiliasi E3
dengan fixture di subtransaksi PostgreSQL. Contoh 7 hari menghasilkan 61
pesanan dari 60 pembeli, empat kombinasi rute dan kurir, serta 16 pembeli
ulang dari 40 penjual yang telah menyelesaikan 30 hari pengamatan.
Uji melewati trigger checkout yang sama dan memeriksa jalur Data toko
melalui RPC admin sebelum rollback. Pengujian meliputi perubahan katalog,
referensi terlambat, karantina konflik, pengulangan transaksi, kategori berbeda, batas waktu
tepat dan terlambat satu detik, penjual yang belum cukup lama, konflik
quote, kelompok kecil dan bukti hilang. Semua baris contoh dibatalkan
sebelum penyimpanan hasil agregat. Tidak ada panggilan ke provider.

## Sumber aktivitas

Aplikasi pembeli hanya memasang collector bila kedua compile-time define
berikut terpenuhi pada build terisolasi dengan sesi pembeli A5 yang valid.

- `ONGKIRIN_MARKETING_LOCAL=true`
- `SUPABASE_URL=http://127.0.0.1:56821`

Flag klien default mati. Tidak ada pengumpulan dari akun hosted atau anonim.
A5 menyediakan Auth dan fungsi lokal, tanpa membuka endpoint REST katalog
ke browser. Ini bukan konfigurasi untuk menjalankan semua fitur toko.
Startup menjalankan [probe Dart](../../tool/admin-review/visit_probe.dart)
lewat sesi baru. Token hanya lewat stdin. Probe mencatat kunjungan, empat
koleksi, detail dan upaya menambah keranjang tanpa write. Hasil wajib
menunjukkan satu kunjungan, empat koleksi dan tahap keranjang tetap false.
Runner membersihkan kunjungan tersebut sebelum mengangkat akun menjadi
operator sementara. Auth pembeli, operator, dan sesi dicabut masing-masing
menghasilkan 200, 403, 401 pada collector.

Saat halaman Admin terbuka dengan sesi aktif dan tabel kunjungan kosong,
[uji batas periode](ad05_marketing_windows_local.sql) dapat dijalankan lewat
socket kontainer A5. Uji ini memeriksa 9 vs 10 kunjungan, perbedaan periode
7 dan 30 hari, serta isolasi penjualan. Data tambahan di-rollback.

`POST /functions/v1/marketing-events-v1` menerima JSON terbatas 180 byte
dengan bearer Auth. CORS hanya untuk origin loopback yang ditetapkan.
Waktu dan identitas sesi berasal dari server.

| operation | Parameter tambahan | Syarat |
| --- | --- | --- |
| CATALOG | Tidak ada | Membuka Toko dari navigasi, pencarian atau Home |
| COLLECTION | collection | Hanya seller-essentials, koleksi-hadiah, bundling-pilihan, saatnya-restock |
| DETAIL | product_id | Produk berhasil dimuat, aktif dan dalam cakupan A5 |
| CART | product_id | Setelah penambahan berhasil, server wajib melihat peningkatan jumlah dibanding saat detail dibuka |

Respons sukses hanya menyatakan sinyal diterima. Klien tidak dapat mengirim
status lunas, nominal, kuantitas, waktu, ID pesanan, ID pengguna atau metadata.
Transport bersifat best effort, antrean dibatasi 16, timeout tiap kiriman 3
detik. Sinyal dibatalkan saat sesi berganti. Tidak ada retry penyimpanan
perangkat. Kegagalan tidak menahan transaksi. Tambah yang sangat cepat
sebelum detail tercatat dapat tidak terhitung. Pilihan ini mencegah atribusi
tanpa bukti kenaikan kuantitas.

## Penghitungan dan pembatasan

- Satu kunjungan per sesi Auth per hari UTC. Pembukaan koleksi yang sama
  berulang dalam kunjungan itu dihitung sekali. Satu orang dengan dua sesi
  dapat menyumbang dua kunjungan. Grafik tidak mengukur pengguna unik.
- Urutan wajib katalog, detail, produk yang ditambahkan, pembayaran dalam
  hari yang sama. Satu generasi cart hanya dapat terikat ke satu kunjungan.
  Untuk pesanan dengan beberapa baris, gunakan atribusi terakhir lalu ID
  kunjungan sebagai pemecah seri. Hanya cart claim consumed, cohort A5,
  order v2 tanpa review, transaksi canonical dan event applied dengan
  jumlah cocok yang dihitung. Tidak ada callback klien untuk tahap lunas.
- Supresi berlaku per kelompok. Funnel membutuhkan minimal 10 pada tahap
  akhir dan setiap selisih antartahap. Setiap koleksi juga minimal 10.
  Tampilan menampilkan jumlah dan proporsi dari tahap awal untuk funnel,
  serta urutan koleksi berdasarkan kunjungan terbanyak.
- [Skema A5](../../tool/admin-review/marketing.sql) dipasang hanya lewat
  socket Compose khusus. Tidak ada migration atau grant hosted. Tabel
  privat memakai RLS tanpa policy langsung. RPC hanya service role.
  Tabel kunjungan tidak berisi identitas akun. Pemetaan sesi, produk dan
  generasi keranjang tetap privat. Startup membersihkan pemetaan sesi
  sebelum hari ini dan rekaman kunjungan di luar 90 hari.
- Penerapan hosted membutuhkan keputusan cakupan, persetujuan pengumpulan,
  jadwal retensi terotomasi, monitoring cakupan dan verifikasi tambahan.
  Sumber kota dan kelayakan seller harus disetujui sebelum penggunaan hosted.
