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
Hanya dua array agregat disimpan di `review_local.scenario_report`. Tidak ada
panggilan Midtrans atau pesanan tambahan pada laporan A5.

Jika satu atau kedua kelompok data toko cukup besar, panel mengutamakan
Data toko. Jika keduanya tidak tersedia dan ada contoh, panel mengutamakan
Skenario. Kartu penjualan dan pembayaran selalu memakai laporan toko.
Kolom contoh tetap terpisah dalam DTO dan tidak mengisi agregat aktif.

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
  Retensi seller dan koridor kurir tetap menunggu sumber terverifikasi.
