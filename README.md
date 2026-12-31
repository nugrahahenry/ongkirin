# 📦 Ongkirin

Kalkulator ongkos kirim domestik Indonesia berbasis Flutter, RajaOngkir, Leaflet, dan OpenStreetMap. Ongkirin membantu pengguna memilih lokasi, memasukkan berat paket, membandingkan kurir, dan melihat gambaran rute dalam satu alur yang ringkas.

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white)
![Platform](https://img.shields.io/badge/platform-Android%20%7C%20Windows%20%7C%20Web-0F766E)
![Status](https://img.shields.io/badge/status-active%20development-F59E0B)

> 🚚 **Cek cepat. Bandingkan jelas. Pilih layanan yang paling masuk akal.**

## Jalankan toko dan Admin di komputer lokal

Setiap komputer punya database, akun, pesanan dan saldo sendiri. Buka toko
dan Admin pada komputer yang sama untuk melihat perubahan dari kedua sisi.
Gunakan Node.js 24, Flutter dengan Dart 3.11.1 atau lebih baru, Chrome, tar dan
Docker Desktop dalam mode Linux containers dengan Compose v2. Jalankan dari
root repo setelah `git pull`. Tidak perlu login CLI Supabase atau memasukkan
key proyek hosted.

**Pertama kali di komputer baru**, jalankan perintah berikut. Dengan
`--setup` kamu mengizinkan unduhan image Docker yang belum ada, SDK Supabase JS
yang diverifikasi dan dependensi Flutter sesuai lockfile. Ini perlu internet.
Jalankan ulang jika dependensi berubah. Jangan menyalin folder `.dart_tool`,
volume database, sesi browser atau `.env` milik orang lain.

```sh
node tool/admin-local.mjs --setup
node tool/admin-local.mjs --check
```

**Untuk membuka toko dan panel tanpa kunci eksternal** jalankan

```sh
node tool/admin-local.mjs
```

Chrome membuka [panel lokal](http://127.0.0.1:5194/) sebagai operator demo.
Pilih **Lihat toko** untuk membuka [aplikasi pembeli](http://127.0.0.1:5194/?shop=1)
di tab terpisah. Di **Akun**, daftar dengan email uji dan kata sandi khusus.
Sesi pembeli dan operator berbeda. Katalog bersumber dari database lokal yang
sama. Gunakan **Perbarui katalog** setelah stok diubah dari Admin.
Data disimpan di volume Docker. Jangan masukkan identitas atau kata sandi asli.
Secara bawaan checkout dan pembayaran nonaktif. Untuk menguji alur lengkap,
hentikan runner aktif dengan `node tool/admin-local.mjs --stop`. Jika
`proxy/.env` belum ada, salin [contoh konfigurasi lokal](proxy/.env.template)
ke `proxy/.env`. Pertahankan file yang sudah ada. Isi `RAJAONGKIR_API_KEY`,
`MIDTRANS_ENVIRONMENT=sandbox` dan `MIDTRANS_SERVER_KEY` khusus Sandbox.
Simpan kunci hanya di komputer tepercaya dan jangan masukkan ke Git.

```sh
node tool/admin-local.mjs --check --with-sandbox
node tool/admin-local.mjs --with-sandbox
```

Pemeriksaan memvalidasi format konfigurasi tanpa memakai kuota. Untuk tarif
asli dan pembayaran uji tetap diperlukan internet, kuota RajaOngkir dan
Midtrans Sandbox. Untuk Cek Ongkir saja, gunakan `--with-proxy` dengan
kunci RajaOngkir. Gunakan hanya data sintetis dan simulator resmi Midtrans.
Ikuti [langkah checkout dan verifikasi stok](supabase/verification/shop_admin_ux.md#checkout-sandbox).
Untuk pesanan yang sudah lunas, ikuti [pengiriman dan konfirmasi penerimaan](supabase/verification/shop_admin_ux.md#pengiriman-dan-konfirmasi-penerimaan).
Panduan yang sama menjelaskan [input resi](supabase/verification/shop_admin_ux.md#resi-dan-riwayat-pengiriman) dan [notifikasi untuk Admin dan pembeli](supabase/verification/shop_admin_ux.md#notifikasi-dalam-aplikasi).
Lihat juga [pembatalan pesanan dan pengembalian stok](supabase/verification/shop_admin_ux.md#pembatalan-pesanan-dan-pengembalian-stok).
Lihat [panduan penggunaan dan audit UI](supabase/verification/shop_admin_ux.md).

Gunakan komputer pribadi karena pengguna lain di komputer yang sama juga
bisa membuka sesi demo selama server berjalan. Hentikan dengan
`node tool/admin-local.mjs --stop`. Lihat [prasyarat dan daftar uji A5](supabase/verification/ad05_a5_local_review.md).

Untuk verifikasi seller, buka [formulir pengguna](http://127.0.0.1:5194/?seller=1)
dan [dasbor Admin](http://127.0.0.1:5194/) di dua tab selama runner yang sama
aktif. Pilih **Verifikasi seller** di dasbor. Kedua tab memakai akun berbeda.
Lihat [alur pengajuan dan batas verifikasi](supabase/verification/ad05_a5_local_review.md#verifikasi-seller).

Menu **Analitik** menampilkan penjualan, konversi, pembayaran, persediaan
dan kinerja layanan. Untuk menyertakan telemetri Cek Ongkir, mulai runner
dengan `node tool/admin-local.mjs --with-proxy` saat port 8787 bebas.
[Cakupan data dan rumus](supabase/verification/admin_analytics_local.md).

Di **Analitik → Aktivitas belanja**, pilih **Data toko** atau **Skenario**
untuk melihat perjalanan belanja, performa koleksi, kurir per kota dan
pembelian ulang seller. Skenario memakai kelompok sintetis terpisah dan
tidak menambah penjualan, stok atau pesanan. Lihat
[sumber dan batas pengumpulan](supabase/verification/marketing_events_local.md).

Checkout v2 toko A5 yang terdaftar otomatis mencatat bukti kategori dan
status seller. Mode `--with-proxy` mengenali referensi kota dari hasil
pencarian RajaOngkir. Baca [cara menyiapkan referensi privat](supabase/verification/marketing_events_local.md#referensi-privat-a5)
untuk klasifikasi akun, pemetaan tambahan, dan batas waktu laporan.

## ✨ Pengalaman utama

| Langkah | Yang dilakukan | Hasil di layar |
| --- | --- | --- |
| 📍 Lokasi | Cari asal dan tujuan atau gunakan lokasi saat ini | Ringkasan rute yang mudah dibaca |
| ⚖️ Paket | Masukkan berat atau gunakan tombol tambah cepat | Berat otomatis tersinkron dengan form |
| 🚚 Kurir | Pilih satu kurir atau bandingkan semua | Layanan tersedia dikumpulkan dalam satu hasil |
| 🧭 Rute | Buka pratinjau Leaflet atau Google Maps | Garis rute, jarak, dan estimasi perjalanan |
| 💡 Pilihan | Gunakan filter semua, termurah, atau tercepat | Kartu hasil mengikuti konteks filter aktif |

```mermaid
flowchart LR
    A[📍 Asal dan tujuan] --> B[⚖️ Berat paket]
    B --> C[🚚 Pilih kurir]
    C --> D[💰 Hitung ongkir]
    D --> E[📊 Bandingkan hasil]
    E --> F[🧭 Lihat rute]
```

## 🧩 Fitur

- Pencarian asal dan tujuan melalui data RajaOngkir
- Pemakaian lokasi saat ini sebagai saran asal dengan fallback manual
- Tombol tukar asal dan tujuan
- Tombol tambah berat `+250 g`, `+500 g`, `+1 kg`, dan `+2 kg`
- Pilihan kurir tunggal atau semua kurir yang tersedia
- Filter hasil `Semua hasil`, `Termurah`, dan `Tercepat`
- Badge hasil yang mengikuti filter aktif
- Rekomendasi tujuan terakhir yang disimpan secara lokal
- Pratinjau rute Leaflet dengan OpenStreetMap dan OSRM
- Tombol membuka rute lanjutan di Google Maps
- Loading, validasi, empty state, timeout, unauthorized, proxy error, dan server error state
- Proxy Node lokal untuk mengatasi CORS pada Flutter Web
- API key RajaOngkir hanya dibaca dari server proxy
- Registrasi dan login Supabase melalui REST API
- Login Google melalui Supabase Auth dengan OAuth client dari Google Cloud
- Session user disimpan secara aman di perangkat
- Role server-managed untuk `admin` dan `user`
- Fondasi katalog produk dari PostgreSQL Supabase
- Fondasi alamat, keranjang, dan riwayat order yang memakai RLS user
- Payload checkout tidak membawa total harga dari client
- Edge Function checkout untuk validasi stok dan hitung ulang ongkir di server
- Edge Function pembayaran Midtrans Sandbox dan webhook status transaksi
- Controller checkout Flutter untuk alur order dan Snap token

## 🔐 Supabase dan e-commerce

Database e-commerce memakai PostgreSQL melalui Supabase. Schema, RLS, dan migration tersimpan di folder `supabase/`. Detail setup ada di [`supabase/SETUP.md`](supabase/SETUP.md).

Flutter memakai publishable key melalui `SupabaseConfig`. Key publishable boleh berada di aplikasi, sedangkan secret key hanya boleh digunakan backend.

Untuk mengganti konfigurasi saat build:

```powershell
flutter run -d chrome --dart-define=SUPABASE_URL=https://project-ref.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_xxx --dart-define=SUPABASE_AUTH_REDIRECT_URL=http://localhost:8080
```

### Jalur run Web untuk demo bersama

`proxy/.env` sengaja diabaikan Git. Diego perlu membuatnya sekali di komputer
lokal agar publishable key tidak ikut tersimpan di repository. Salin template,
isi `SUPABASE_PUBLISHABLE_KEY` dengan key publishable project yang sama, lalu
jalankan:

```powershell
Copy-Item proxy/.env.example proxy/.env
notepad proxy/.env
tool\run-web-from-env.cmd
```

Script tersebut meneruskan `SUPABASE_URL`, publishable key, redirect
`http://localhost:51987/`, serta gate E3 dan E7 yang dibutuhkan demo. Secret
Supabase, RajaOngkir, dan Midtrans tidak pernah diteruskan ke Flutter.

Menu Akun, alamat, keranjang dan riwayat pesanan memakai sesi pembeli yang sama. Ketersediaan checkout mengikuti konfigurasi build.

Login Google dan pemetaan role dijelaskan di [`supabase/SETUP.md`](supabase/SETUP.md). Login Google tetap dikunci sampai redirect URL yang disetujui diberikan melalui `SUPABASE_AUTH_REDIRECT_URL`. Role berasal dari profil server, sedangkan email baru otomatis mendapat `user`. Secret Google OAuth dan secret Supabase hanya disimpan di dashboard atau backend, bukan di Flutter.

## 🏗️ Arsitektur Web

```mermaid
sequenceDiagram
    participant HP as Chrome HP
    participant Flutter as Flutter Web :8080
    participant Proxy as Node Proxy :8787
    participant API as RajaOngkir
    HP->>Flutter: Buka melalui IP komputer
    Flutter->>Proxy: Request lokasi atau ongkir
    Proxy->>API: Request dengan API key server
    API-->>Proxy: Response tarif
    Proxy-->>Flutter: Response dengan CORS lokal
    Flutter-->>HP: Tampilkan hasil
```

### Jalur data rute

```mermaid
sequenceDiagram
    participant UI as Flutter Web
    participant Proxy as Proxy lokal :8787
    participant Geo as Nominatim
    participant Route as OSRM
    UI->>Proxy: Minta titik asal dan tujuan
    Proxy->>Geo: Cari koordinat lokasi
    Geo-->>Proxy: Koordinat dan label
    Proxy->>Route: Hitung rute mobil
    Route-->>Proxy: Geometri, jarak, durasi
    Proxy-->>UI: Data untuk Leaflet
```

## 🚀 Menjalankan secara lokal

### 1. Siapkan API key RajaOngkir

Buat file `proxy/.env` secara lokal. File ini sudah masuk `.gitignore`.

```env
RAJAONGKIR_API_KEY=isi_api_key_rajaongkir
PORT=8787
```

API key bisa diambil dari Collaborator Dashboard RajaOngkir melalui `Developer → Settings → Api Key`, lalu pilih Shipping Cost APIKEY. Key ini hanya dipakai oleh `proxy/server.mjs` dan Edge Function checkout.

### 2. Jalankan proxy

```powershell
cd proxy
node server.mjs
```

### 3. Jalankan preview Web cepat

Buka terminal kedua dari root project.

```powershell
.\tool\serve-web-fast.ps1
```

Setelah tidak ada perubahan kode Flutter, gunakan cache build.

```powershell
.\tool\serve-web-fast.ps1 -SkipBuild
```

Untuk menguji dari HP, komputer dan HP harus tersambung ke Wi-Fi yang sama. Buka alamat berikut di Chrome HP.

```text
http://192.168.1.5:8080
```

Jangan memakai `localhost` atau `127.0.0.1` dari HP.

### Debug Web dengan hot reload

```powershell
flutter pub get
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8080
```

Proxy tetap harus berjalan di terminal lain.

```powershell
node proxy\server.mjs
```

## 🗺️ Pratinjau rute tanpa API key

Halaman hasil memakai Leaflet untuk tampilan peta, OpenStreetMap untuk tile, Nominatim untuk mencari titik lokasi, dan OSRM untuk menghitung rute mobil. Layanan tersebut dipanggil melalui proxy lokal dan tidak membutuhkan Google Maps API key. Peta menyertakan atribusi OpenStreetMap. Tombol `Buka rute di Google Maps` tetap tersedia untuk navigasi lanjutan.

## 🧯 Membaca status error

| Pesan | Arti | Langkah cepat |
| --- | --- | --- |
| `Proxy tidak bisa menghubungi RajaOngkir` | Proxy atau koneksi internet bermasalah | Pastikan terminal proxy aktif |
| `API key tidak valid` | Kredensial RajaOngkir ditolak | Periksa `proxy/.env` |
| `Kurir atau parameter pengiriman tidak valid` | Kombinasi kota, berat, atau kurir ditolak | Pilih kurir spesifik atau cek input |
| `Layanan RajaOngkir sedang bermasalah (HTTP ...)` | Server upstream mengembalikan error | Coba lagi setelah beberapa saat |

## 🧪 Pemeriksaan kode

```powershell
dart analyze lib test
flutter test --no-pub
node --check proxy/server.mjs
```

Sloth dapat menjalankan pemeriksaan yang sama melalui:

```powershell
.\tool\check.ps1
```

## 🔐 Keamanan API key

- API key Web hanya dibaca dari `proxy/.env`.
- `proxy/.env` sudah diabaikan oleh Git.
- Jangan menaruh API key di `lib/`, `web/`, README, screenshot, log, atau prompt.
- Jika key pernah terlihat di screenshot atau chat, revoke lalu buat key baru.

## 📌 Status pengembangan

Ongkirin sedang dikembangkan dengan fokus pada pengalaman mobile, koneksi Web melalui proxy, pencarian lokasi, pratinjau rute, perbandingan kurir, dan filter keputusan yang mudah dipahami.

## 📄 Lisensi dan kontribusi

Project ini dikembangkan untuk kebutuhan pembelajaran dan pengembangan aplikasi. Perubahan sebaiknya melewati analyzer, test yang relevan, dan pengujian melalui entry point aplikasi sebelum digabungkan.
