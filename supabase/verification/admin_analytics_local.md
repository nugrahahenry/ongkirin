# Analitik Admin v1

## Menjalankan panel

Jalankan `node tool/admin-local.mjs` dari root repo dan buka **Analitik**.
Lihat [A5](ad05_a5_local_review.md) untuk prasyarat dan batas akses.
Tampilan menggunakan bahasa operasional. Semua pesanan berasal dari
fixture Supabase A5 yang terisolasi. Tidak ada transaksi pembayaran eksternal.
Operator di komputer yang sama dapat memakai panel selama runner hidup.

Untuk mengukur Cek Ongkir, hentikan runner dengan `node tool/admin-local.mjs --stop`
lalu jalankan `node tool/admin-local.mjs --with-proxy`. Port 8787 harus bebas.
Mode ini menjalankan salinan tunggal proxy di loopback, dengan konfigurasi
RajaOngkir yang sudah ada. Tidak ada permintaan provider otomatis. Pencarian dan
cek tarif yang diminta pengguna tetap dapat memakai kuota provider. Proxy
mandiri dan Edge Function checkout tidak mengirim sampel ke panel ini.
Tunggu satu interval lima detik dan pilih **Muat ulang analitik**.

## Batas akses

- Flutter memakai `POST /functions/v1/admin-analytics-v1` dengan sesi Auth.
  Body hanya memuat `operation` dan `window_days` (7, 30 atau 90).
- Dua operasi memerlukan izin independen. Server memeriksa sesi aktif, role,
  email terkonfirmasi dan capability. Endpoint terbatas pada target lokal.
  401 membatalkan sesi di UI, 403 membatasi akses, 422 menolak input.
  Periksa ulang izin sebelum memberi akses ke environment lain.
- RPC pembaca dan pencatat hanya diberikan pada service role. Tabel privat
  memakai RLS tanpa grant langsung ke client. Hasil hanya berupa agregat.
  Tidak ada export, identitas pembeli, koordinat, payload pembayaran, alamat
  atau pengumpulan klik dari aplikasi. Tidak ada perubahan izin hosted.
- Migration `20261231103000_ad05_admin_analytics.sql` menambahkan dua
  capability ke daftar yang diizinkan, tiga tabel privat dan RPC terkait.
  Hanya runner A5 yang memberikan kedua izin ke operator sementara.
  Hentikan runner untuk mencabut akses dan mempertahankan volume lokal.

## Contoh respons

Contoh format untuk `ADM-ANALYTICS-SYSTEM`. Waktu dan sampel berubah tiap kali
laporan diambil. `through_day` adalah batas akhir eksklusif UTC.

```json
{
  "schema_version": 1, "operation": "ADM-ANALYTICS-SYSTEM",
  "scope_label": "isolated_demo", "data_status": "ready",
  "as_of": "2026-12-31T10:00:00.000Z",
  "data": {
    "window_days": 7, "through_day": "2026-12-31",
    "critical_skus": 2, "reserved_skus": 2, "threshold": 5,
    "fulfillment_review": 1, "paid": 2, "expired": 1,
    "admin_samples": 28, "admin_p95_ms": 357,
    "shipping_samples": 0, "shipping_p95_ms": null, "shipping_timeouts": 0
  }
}
```

Respons `ADM-ANALYTICS-MARKETING` memakai envelope sama dengan operation
yang diminta dan objek `data` berikut.

```json
{
  "window_days": 7, "through_day": "2026-12-31",
  "checkouts": 5, "converted": 2, "sales_idr": 8000, "paid_orders": 2,
  "funnel": null, "collections": null, "retention": null, "corridors": null,
  "scenario": {
    "funnel": [60,41,25,12], "collections": [38,17,25,12],
    "retention": [40,16],
    "corridors": [["3171","3273","jne",22],["3171","3273","jnt",16],
                  ["3171","3275","sicepat",13],["3171","3578","jne",10]]
  }
}
```

## Membaca angka

- Transaksi memakai hari UTC lengkap hingga kemarin. Pesanan hari berjalan
  masuk setelah pergantian hari. Fixture yang sudah di luar periode tidak
  digeser tanggalnya. Penjualan adalah subtotal produk dibayar dalam periode,
  tanpa ongkir. Pembayaran berhasil = lunas / (lunas + kedaluwarsa).
  Konversi = checkout baru yang lunas sebelum batas akhir / seluruh checkout
  baru. Pembagi nol ditampilkan sebagai tanda pisah.
- Hanya cohort eksplisit checkout v2. SQL mencocokkan invoice, transaksi
  terakhir, nominal, status sesi, pembayaran dan event applied. Event duplikat
  tidak menambah hitungan. Pesanan bertanda review tidak dianggap lunas.
- Persediaan dan review mengikuti kondisi saat halaman dimuat. Stok kritis
  memakai SKU aktif dengan stok tersedia ≤ ambang. Reservasi menghitung SKU
  dengan reserved_stock positif. Ambang hilang atau stok inkonsisten membuat
  hitungan kritis tidak tersedia.
- Latensi memakai jendela berjalan hingga sekarang. P95 diambil dari durasi
  respons berhasil. Rasio timeout memakai seluruh upaya upstream, termasuk
  error. Permintaan yang ditolak sebelum fetch tidak dihitung. Pengukuran Admin
  mencakup POST A1–A4 berstatus 200 atau 5xx termasuk smoke awal. Analitik
  tidak mengukur dirinya sendiri. Tanpa sampel berhasil, nilai P95 adalah null.
- Sampel kinerja proxy hanya mengirim hasil dan milidetik melalui IPC ke proses induk.
  Buffer 250 sampel, ID acak untuk retry, penulisan setiap lima detik.
  Kegagalan telemetri tidak menahan jawaban tarif. Sampel dapat hilang saat
  buffer penuh atau proses berhenti paksa. Saat startup A5 membuang sampel
  yang lebih lama dari 90 hari.
- Mode `--with-proxy` juga mengirim kamus ID lokasi dan kode BPS lewat
  pesan IPC terpisah. Tidak ada identitas, kata pencarian, alamat, atau
  relasi ke sampel kinerja. Lihat [sumber privat A5](marketing_events_local.md#referensi-privat-a5).
- Di A5, [kunjungan dan pesanan](marketing_events_local.md) menyediakan empat
  agregat saat operator membaca laporan. Objek opsional `scenario` berisi
  data sintetis terpisah. Dua contoh independen memakai penyebut berbeda.
  Funnel berurutan katalog, detail, keranjang, lunas. Koleksi berurutan
  seller-essentials, koleksi-hadiah, bundling-pilihan, saatnya-restock.
  Retensi memuat penjual yang memenuhi syarat dan yang kembali dalam 30 hari.
  Rute memuat kode kota asal, tujuan, kode kurir dan jumlah order (maksimal lima
  rute). Kelompok atau selisih funnel/retensi di bawah 10 disembunyikan.
  Satu rute dengan kurang dari 10 kontributor menyembunyikan seluruh daftar.

## Verifikasi

Startup memeriksa preflight DB, akses 200/403/401, dua capability terpisah,
periode invalid, konsistensi dengan katalog dan pesanan. Selama sesi aktif
[uji SQL](ad05_analytics_local.sql) dijalankan melalui socket kontainer A5 dan
selalu rollback. Pengujian mencakup P95, batas periode, kelompok kecil,
dan duplikasi event. Data sintetis tambahan tidak disimpan di laporan.

```sh
flutter test --no-pub test/admin_analytics_test.dart test/admin_local_workspace_test.dart
node --test test/admin_analytics.test.mjs test/rajaongkir_proxy_integration.test.mjs
```
