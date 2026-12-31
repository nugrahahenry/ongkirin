# Persiapan uji online Ongkirin

**Status setelah pemasangan dari `3e94341`** — paket database dan sembilan Edge Functions versi 1 sudah terpasang di proyek Ongkirin terhubung. Akses pilot masih ditutup. Belum ada publikasi Web, perubahan origin, pengaturan pembayaran, atau pendaftaran peserta dan operator dalam tahap ini.

## Bukti pemasangan

1. Seluruh DDL diuji dalam transaksi rollback di target. Audit sesudahnya memastikan kedua schema privat belum ada dan 14 RPC masih belum terpasang. SQL kandidat dijalankan satu kali setelah konfirmasi ini.
2. SHA-256 berkas `candidate.sql` adalah `b5e04b2914576ad37395be420c94f11327d1080b7aac17cf6df67dade1f03930`. Pasca-commit, 19 RPC ditemukan. Lima hash E3 tetap identik, grants dan RLS yang diperiksa sesuai. Ketiga trigger aktif. Pemeriksaan ulang toko, SKU dan reservasi lulus.
3. `hosted_pilot_postflight.sql` memeriksa 33 tabel privat, akses schema, pembatasan kolom pembatalan dan ketiadaan pendaftaran saat instalasi. Hasil `enrollment_empty=true` berlaku sebelum pilot dibuka. Nilai null berarti sesi audit tidak dapat memastikan status pendaftaran.
4. Sembilan fungsi baru terdaftar ACTIVE dengan verifikasi JWT menyala. Flag global dan fitur belum disetel. POST kosong tanpa token ditolak HTTP 401 untuk kesembilan fungsi. Versi dan waktu pembaruan enam fungsi lama tidak berubah. Hasil 401 menguji gateway. Pengujian atas sesi pembeli dan Admin di hosted masih menunggu aktivasi yang disetujui.

**Jangan ulangi pemasangan di proyek ini.** Tabel riwayat migrasi CLI tetap tidak ditemukan. Simpan catatan pemasangan manual ini sebagai acuan sampai ada rencana rekonsiliasi terpisah. Untuk mengecek keadaan saat ini jalankan hanya ketiga query read-only berikut. Langkah pemasangan di bawah berlaku untuk target baru yang baseline-nya sesuai.

## Kondisi sebelum pemasangan

Audit hanya-baca terhadap proyek terhubung yang berlabel production, pada baseline Git `e92f345`, menghasilkan bukti berikut.

| Pemeriksaan | Hasil |
| --- | --- |
| Database | 15 tabel ada dengan RLS aktif. Lima hash definisi RPC transaksi cocok dengan paket. Hak execute kelima RPC sesuai dan klien tidak bisa menulis langsung ke orders. |
| Prasyarat | Izin lock Auth tersedia. SKU dan toko demo memenuhi syarat, reservasi konsisten, hak akses quote dan keranjang sesuai. Tidak terdeteksi produk atau toko aktif di luar demo. |
| Selisih | Dua schema privat dan 14 RPC baru belum ada. Tabel riwayat migrasi Supabase tidak ditemukan. Jangan menjalankan ulang migrasi lama, db push, reset atau repair. |
| Edge aktif | create-checkout-quote-v2 v10, commit-checkout-v2 v8, create-payment-v2 v9, refresh-payment-status-v2 v9, midtrans-webhook-v2 v9, admin-audit-v2 v2. Versi aktif tidak membuktikan kesamaan source atau keberhasilan pembayaran. |
| Secret | Nama konfigurasi RajaOngkir, Midtrans, origin dan akses Supabase terdeteksi. Nilai, kuota, callback dan jenis key Sandbox belum diuji online. |
| Batas bukti | Pemeriksaan RLS menilai flag dan grants tertentu. Pengujian lintas akun, seller, order, refund, sesi dan rollback dilakukan di Docker. Belum ada transaksi baru di hosted. |

## Pemeriksaan berulang tanpa publikasi

Dari root repo, gunakan Flutter dan Docker Linux yang sudah dikonfigurasi. Runner tidak mengambil image baru. Pengujian memakai database sementara tersendiri dengan data sintetis. Proses ini tidak mengubah database A5.

```powershell
node tool/hosted-release.mjs
node tool/hosted-smoke.mjs
node --test
flutter test --no-pub
dart analyze lib test
.\tool\build-hosted-web.ps1 -Rehearse
```

Generator memeriksa SHA-256 untuk enam migrasi AD-05 dan sebelas modul yang dipilih. Hasil di `.dart_tool/hosted-release/` terdiri dari `rehearse.sql` yang diakhiri rollback dan `candidate.sql` yang diakhiri commit. **Keduanya berisi DDL dan mengambil lock.** Jangan jalankan di hosted saat audit. Build latihan di `build/hosted-rehearsal` memakai domain .invalid dan kunci pengujian. Jangan publikasikan direktori itu.

Untuk audit remote ulang gunakan CLI terautentikasi, dengan `$ProjectRef` yang telah dicocokkan ke Dashboard. Perintah berikut sesuai dengan CLI 3.7 yang diuji, dan menghasilkan metadata serta indikator tanpa detail akun atau pesanan.

```powershell
$env:NODE_USE_SYSTEM_CA='1'
$env:DENO_TLS_CA_STORE='system'
npx --offline supabase db query "--remote=$ProjectRef" --read-only -o json --file supabase/verification/hosted_release_inventory.sql
npx --offline supabase db query "--remote=$ProjectRef" --read-only -o json --file supabase/verification/hosted_store_readiness.sql
# Jalankan hanya jika kedua schema pilot sudah ada.
npx --offline supabase db query "--remote=$ProjectRef" --read-only -o json --file supabase/verification/hosted_pilot_postflight.sql
npx --offline supabase functions list "--remote=$ProjectRef"
```

## Keputusan sebelum aktivasi atau pemasangan di target baru

1. Pilih proyek staging terpisah dan satu domain HTTPS untuk aplikasi. Jika memilih proyek terhubung, pemilik harus menyetujui risiko berbagi katalog, stok, Auth dan callback dengan aplikasi lama. `ONGKIRIN_APP_ORIGIN` juga dipakai fungsi checkout v2 sehingga perubahan bisa memutus alur localhost. Gunakan origin tanpa slash penutup.
2. Pastikan proyek memiliki baseline E3 yang sama. Proyek kosong memerlukan bootstrap dan validasi E3 terpisah. Paket hanya untuk selisih sesudah E3. Simpan bukti backup/restore, versi Edge, pengaturan Auth dan rencana pemulihan. Periksa ulang SHA paket yang telah disetujui.
3. Persetujuan saat ini hanya mencakup SQL kandidat, grants dan sembilan Edge Functions dalam kondisi nonaktif di proyek terhubung. Konfigurasi rahasia, pendaftaran UUID penguji/operator dan toko, perubahan origin, aktivasi fitur dan publikasi Web memerlukan persetujuan lanjutan. Batasi akses Web saat uji. Izin pada modul baru tidak membatasi otomatis semua rute E3 lama.
4. Gunakan akun uji dengan email yang dikuasai, verifikasi email dan sandi unik. Ganti kredensial yang sempat dibagikan sebelum akses online. Jangan menggunakan operator dengan sandi contoh atau meneruskan secret ke penguji. Tentukan persetujuan serta retensi foto komplain dan telemetri sebelum membuka masing-masing fitur.

## Urutan setelah disetujui

- Tinjau SQL di staging terlebih dahulu. Paket menambah `ongkirin_admin`, `ongkirin_ops`, 14 wrapper server, revision dan trigger produk/bundle, kolom `orders.shop_cancelled_at` serta trigger pengaitan order baru. Paket tidak menambah operator, mengisi saldo, mengambil alih order lama, atau memodifikasi kelima RPC transaksi. Kedua schema privat harus tetap di luar daftar schema Data API. Pastikan role eksekusi tepercaya, periksa hasil rollback dahulu, kemudian jalankan kandidat tepat sekali. Ulang audit. Semua 19 RPC harus ada dengan grants yang tepat, lima hash E3 tetap sama.
- Siapkan Edge dalam keadaan tertutup. Gunakan URL proyek, service role dari runtime, `ONGKIRIN_ADMIN_A1_JWT_ISSUER` sesuai URL proyek ditambah `/auth/v1`, `ONGKIRIN_HOSTED_DEMO_REF` dan `ONGKIRIN_APP_ORIGIN`. Pertahankan verifikasi Auth dan cek session per request. Jangan mengirim service key ke Flutter. Pertahankan `ONGKIRIN_HOSTED_DEMO_ENABLED` mati selama konfigurasi. Jangan memasang flag lokal, bootstrap operator atau router A5.
- Pasang hanya fungsi yang dibutuhkan, termasuk modul impor bersama. Periksa login JWT dengan gateway aktual. Pertahankan fungsi lama dan webhook Sandbox. Aktifkan per tahap setelah persetujuan.

| Fungsi | Flag tambahan di server |
| --- | --- |
| admin-read-v1 | ONGKIRIN_ADMIN_A1_ENABLED |
| admin-catalog-read-v2 | ONGKIRIN_ADMIN_A2_ENABLED dan ONGKIRIN_ADMIN_A2_CURSOR_SECRET |
| admin-stock-v1, admin-catalog-write-v1 | ONGKIRIN_ADMIN_A3_ENABLED |
| admin-orders-read-v1 | ONGKIRIN_ADMIN_A4_ENABLED dan ONGKIRIN_ADMIN_A4_CURSOR_SECRET |
| admin-analytics-v1 | ONGKIRIN_ADMIN_ANALYTICS_ENABLED |
| order-fulfillment-v1 | ONGKIRIN_FULFILLMENT_ENABLED |
| seller-applications-v1 | ONGKIRIN_SELLER_ENABLED |
| marketing-events-v1 | ONGKIRIN_MARKETING_ENABLED |

Gunakan dua secret cursor acak berbeda dengan panjang minimal 32 byte. Setiap flag hanya aktif dengan nilai `true`. Konfirmasi server memakai Midtrans Sandbox dan URL notifikasi berakhir dengan `/functions/v1/midtrans-webhook-v2`. Cocokkan Site URL, redirect Auth, OAuth dan return Snap dengan domain HTTPS resmi. Jangan membuat pembayaran dari redirect saja.

### Cakupan dan akses

- Daftarkan hanya UUID pembeli terverifikasi di `ongkirin_ops.participants`. Akses layanan purnajual, seller dan event mensyaratkan keanggotaan tersebut. Hanya order E3 baru peserta pada toko demo aktif dengan alamat disetujui di `ongkirin_admin.approved_demo_stores` dan `ongkirin_ops.store_scope` masuk kelompok operasional.
- Gunakan profil operator terpisah dengan role admin dan hak minimum di `ongkirin_admin.operator_capabilities`. Mulai dari ADM-CAP, ADM-PROFILE dan ADM-STORES. Otorisasi mutasi stok, katalog, pesanan dan analitik satu per satu. Daftar `ongkirin_ops.operator`, `shipping_operators`, `support_operators` dan `seller_reviewers` memiliki fungsi berbeda. Persetujuan refund perlu izin pesanan dan dukungan. Jangan memberikan semua hak kepada pembeli.
- Jangan salin fixture atau akun lokal. Penarikan akses perlu mencabut hak terkait dan mengakhiri sesi Auth. Uji ulang token lama. Inventaris dan pembayaran yang sudah terjadi tetap harus direkonsiliasi.

### Web dan proxy

Sajikan build statis dan reverse proxy dalam satu origin HTTPS. Jalankan `proxy/server.mjs` di jaringan privat dengan `RAJAONGKIR_API_KEY` dan `APP_ORIGIN` untuk Web. Teruskan `/api/v1/`, `/geocode/reverse` dan `/maps/route` ke proxy, pertahankan path dan query. Jangan membuka port 8787 ke publik. Pasang pembatasan laju di depan proxy, batasi ke penguji, jangan log header Auth, isi permintaan atau parameter alamat. Tinjau persetujuan lokasi dan metrik. Bridge timing dan pemetaan kota A5 memakai IPC lokal sehingga data terkait belum otomatis masuk di hosted.

Setelah origin dan proyek disetujui, build dari `lib/main.dart` menggunakan hanya pasangan SUPABASE_URL dan SUPABASE_PUBLISHABLE_KEY di environment atau proxy/.env. Kedua nilai harus dari proyek yang sama. Contoh berikut membuat paket lokal dengan Admin, seller dan purnajual. Marketing memerlukan opsi eksplisit `-WithMarketing`.

```powershell
.\tool\build-hosted-web.ps1 -ProjectRef $ProjectRef -WebOrigin $WebOrigin -WithAdmin -WithFulfillment -WithSeller
```

Publikasikan hanya isi `build/hosted-web` setelah persetujuan. Jangan mengunggah root proyek, file env, SQL atau folder review lokal. Login melalui akun biasa. Tombol Akun → Panel Admin memeriksa ADM-CAP sebelum menampilkan data.

### Uji penerimaan Diego

1. Penguji masuk, cek katalog, pencarian alamat, tarif asli dan quote. Pastikan pengguna biasa mendapat 403 untuk operasi Admin dan sesi dicabut mendapat 401.
2. Pesan SKU demo, bayar di Sandbox, cocokkan invoice dan nominal. Pastikan status Diproses berasal dari backend, reservasi dikonsumsi sekali, dan callback duplikat tidak mengurangi stok lagi.
3. Uji resi, pengiriman, notifikasi dan konfirmasi pembeli sampai Selesai. Gunakan pesanan terpisah untuk pembatalan dan komplain. Pakai foto uji bebas data pribadi. Periksa kredit tunggal, pembelian ulang, saldo akhir dan otorisasi lintas akun. Saldo hanya untuk belanja internal.
4. Uji pengajuan seller, keputusan operator dan statistik sesuai izin. Jangan menyimpulkan metrik nol dari data yang belum tersedia.

### Pemulihan

Jika ada kegagalan, hentikan akses pilot, nonaktifkan flag hosted global dan fitur terkait, pulihkan bundle, origin, redirect dan versi fungsi sebelumnya. Jangan mematikan webhook yang memproses transaksi tertunda. Flag Web tidak membatalkan trigger database. Hentikan penerimaan order pilot dan tinjau dampak trigger secara terpisah. Sebelum commit gunakan rollback transaksi. Setelah commit pertahankan riwayat order, saldo, foto dan audit, lalu susun perbaikan maju yang ditinjau pemilik. Jangan reset, drop schema, hapus ledger atau melakukan repair otomatis.
