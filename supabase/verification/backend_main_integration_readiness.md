# Kesiapan integrasi backend dan rollout Ongkirin

## Ref aktual dan resolusi

Verifikasi GitHub dengan `git ls-remote --heads origin`. `origin/main=105a2ba` (parent `2067dae` dan `2312aba`), `origin/backend/henry=e65e53d`, `origin/frontend/henry=2312aba`. Baseline `28c8f0d` sudah menjadi ancestor. `origin/main...e65e53d` adalah 37/0 dan `origin/main...origin/frontend/henry` adalah 31/0 berdasarkan `git rev-list --left-right --count`. Kedua branch sudah tergabung. Urutan yang terjadi adalah backend di `2067dae`, lalu frontend di `105a2ba`. Tidak ada merge ulang yang diperlukan untuk empat overlap historis ini.

| Path overlap | Resolusi di `105a2ba` dan guard review |
| --- | --- |
| `lib/data/services/supabase_rest_service.dart` | Git menyatukan copy frontend dengan ekstraksi error backend `msg → message → reason`; status HTTP tetap tersedia. Tinjau perilaku berdasarkan kode/status, jangan ganti seluruh file dari branch lama. |
| `lib/features/addresses/address_screen.dart` | Git menyatukan UX frontend dan mapping hasil RajaOngkir spesifik ke district/city/province dengan fallback hierarki. ID wilayah tetap dari hasil yang dipilih. |
| `lib/features/orders/order_detail_screen.dart` | Satu konflik tekstual pada merge frontend. Header/ilustrasi frontend dipertahankan bersama download HTML nota dan review status dari backend; label bisa membungkus. `test/order_detail_invoice_layout_test.dart` menutup regresi di viewport 390 dan 320 dp dengan teks sampai 200%. |
| `lib/features/payment/payment_screen.dart` | Git menyatukan copy/ilustrasi frontend serta observer resume, refresh setelah kembali dari Sandbox, dan halaman sukses yang hanya mengikuti konfirmasi backend. Tidak memakai callback provider sebagai bukti paid. |

Integrasi berikut hanya perubahan backend sejak `e65e53d`. Gunakan diff tiga titik terhadap `origin/main` untuk delta baru, dan diff `e65e53d..HEAD` untuk checkpoint ini. Diff dua titik terhadap branch frontend menunjukkan perbedaan historis dan tidak boleh dipakai sebagai patch. Probe merge sebelum persetujuan owner. Diff hasil proyeksi terhadap `origin/main` harus hanya berisi proxy, tes proxy, dan dokumen ini beserta kontrak. Tidak ada perubahan `lib/`, migrasi, kontrak UI runtime, atau Edge Function.

Delapan flag di `lib/core/config/supabase_config.dart` terbukti default `false` pada ketiga ref. Nama lengkap `ONGKIRIN_{E3_TRANSACTIONS,E7_ORDERS,E7_ADDRESSES,E7_PAYMENT_SANDBOX,E8_ROUTE_MAP,E8_STORES,E8_TRACKING,E8_PACKING_ASSISTANT}_ENABLED`. Ini memverifikasi default source. Build yang dihasilkan nanti harus diaudit juga untuk `--dart-define` override. Flag A1 server terpisah dan off secara default.

## Verifikasi dan urutan rollout

1. Tentukan proyek demo terpisah dan dapatkan read-only baseline. Periksa migration ledger jika tabel `supabase_migrations.schema_migrations` ada, lalu [inventaris grants, RLS dan routine](ad05_deployed_inventory.sql) serta [preflight A1](ad05_a1_database_preflight.sql) dalam transaksi read-only. Bandingkan definisi, effective ACL termasuk column grants, owner-only RLS dan schema Data API dengan baseline lokal. Untuk perubahan historis via SQL Editor, selisih ledger saja tidak cukup untuk mengulang migrasi. Telusuri definisi dan bukti perubahan sebelum meminta persetujuan koreksi.
2. Baseline fresh lokal menggunakan PostgreSQL 18 loopback disposable dengan Auth sintetis. 25 migrasi, `database_checks_pass=true`, RLS aktif 21/21, grant transaksi terbatas service_role untuk tiga role API yang diperiksa. Fixture buyer/admin menguji ownership, privasi payload, larangan write role, dan akses RPC langsung. Fixture A1 memverifikasi role/capability, filter toko demo, profil sendiri, demotion, ban dan revocation. Catatan smoke Supabase lokal terdahulu di [ledger AD-05](ad05_backend_readiness.md), 200/403/401. Diff handler A1 dan migrasi A1 terhadap SHA smoke 8c78686 kosong. Docker Linux engine sedang berhenti saat audit ini, sehingga Edge/GoTrue belum diulang. Proyek demo hosted terpisah dan metadata deployed belum terverifikasi. Preflight hosted tetap gate aktivasi.
3. Checkout/payment lokal lulus replay key/quote, konflik key untuk quote berbeda, deny lalu capture ID baru, event duplikat dan expiry pada fixture SQL. Hanya expiry terminal terverifikasi yang melepaskan reservasi di alur ini dan mengubah order ke cancelled; fixture attempt `cancel` tetap pending dan reservasi tetap held. Node 40/40 termasuk uji HTTP proxy pada loopback dengan upstream simulasi dan A1 smoke runner dengan stub. Flutter terfokus 10/10 termasuk serialisasi invoice, konfirmasi dan redirect Sandbox, serta kontrak checkout. Bukti merge `105a2ba` mencakup Flutter 256/256. Tidak ada transaksi Sandbox baru atau download invoice live dalam audit ini.
4. Setelah target, preflight dan approval tersedia, jalankan smoke demo A1 (admin 200, buyer 403, sesi dicabut 401) dengan operator, buyer dan toko yang terisolasi. Setelah aktif per capability di demo, pastikan checkout consumer tetap owner-only dan uji E2E quote/commit/replay, Midtrans Sandbox, expiry, serta invoice unduh di Chrome dengan fixture yang disetujui. Pelajari [kontrak Admin A1–A2](ad05_a1_a2_rollout_contract.md) dan [draft Analytics](admin_analytics_read_contract_draft.md) sebelum provisioning operasi baru.
5. Minta izin terpisah untuk update ke `main`, deployment, perubahan DB/privilege dan aktivasi flag. Rollback proxy ke artefak sebelumnya jika health gagal. Matikan flag operasi yang bermasalah dan rollback Edge yang relevan; pertahankan ledger checkout/payment dan data reservasi.

### Proxy RajaOngkir

Route destination/cost tetap mempertahankan sukses provider dan allowlist. Error konfigurasi kosong tetap HTTP 500 dengan `RAJAONGKIR_NOT_CONFIGURED`. HTTP 429 menjadi `RAJAONGKIR_RATE_LIMITED`; 4xx provider lain dipertahankan statusnya dengan `RAJAONGKIR_UPSTREAM_REJECTED`. Gangguan jaringan/5xx upstream memberi HTTP 502 dan `RAJAONGKIR_UPSTREAM_UNAVAILABLE`. Deadline 20 detik sampai body terbaca memberi 504 dan `RAJAONGKIR_UPSTREAM_TIMEOUT`. Error provider dan exception jaringan tidak diteruskan. Redirect upstream ditolak agar header key tetap hanya dikirim ke origin yang ditentukan. Edge quote hosted merupakan jalur terpisah, dengan retry terbatas dan sanitasi log versi `main`; perubahan proxy tidak mengganti jalur tersebut.

### Kesiapan adapter

| Adapter | Bukti dan blocker |
| --- | --- |
| Favorites | REST CRUD, model dan controller account-scoped ada. Route masih gated; perlu smoke dua user pada RLS hosted dan account switch sebelum aktif. |
| Notifications | UI placeholder; feed owner-bound, event producer dan delivery belum tersedia. |
| Tracking | Empty state dan flag tersedia; kontrak tracking provider, akses owner dan data peristiwa belum terverifikasi. |
| Store Locator | Preview terisolasi, tabel store dan A1 demo projection tersedia. Consumer locator membutuhkan DTO store aktif, koordinat terverifikasi dan gate store. DTO A1 tidak mengirim koordinat. |
| Packing Assistant | Presentasi edukasi sudah ada dan kolom `length_cm,width_cm,height_cm` nullable tersedia di schema katalog. Perlu pengukuran SKU yang terverifikasi, read projection dimensi dan aturan kecocokan yang diuji. Jangan buat rekomendasi berbasis berat saja. |

### Keputusan owner sebelum rollout

| Keputusan | Konfigurasi atau bukti |
| --- | --- |
| Target demo dan operator | Project ref demo terpisah; bukti scope, Auth settings dan Data API schemas; capability operator, toko fasilitas yang disetujui dan dua akun uji. Env runner `ONGKIRIN_A1_SMOKE_*` di shell owner, bukan di repo. |
| A1 dan aplikasi | `SUPABASE_URL`, publishable key untuk build dan Auth redirect yang persis sesuai origin. Edge memakai `SUPABASE_SERVICE_ROLE_KEY` atau `SUPABASE_SECRET_KEY` di server, `ONGKIRIN_APP_ORIGIN`, dan `ONGKIRIN_ADMIN_A1_JWT_ISSUER` jika berbeda dari issuer default proyek. Jadwalkan aktivasi eksplisit `ONGKIRIN_ADMIN_A1_ENABLED`. |
| Provider | `RAJAONGKIR_API_KEY` server-only pada proxy dan Edge quote, quota/region mapping valid, `APP_ORIGIN` proxy. `MIDTRANS_SERVER_KEY` Sandbox, `MIDTRANS_ENVIRONMENT=sandbox`, callback origin dan notification URL ke webhook v2 di demo. |
| Katalog/order | Threshold `T`, kebijakan zero-price, origin/bucket gambar, scope lineage pesanan dan purpose agregat lintas user. PII, mutasi dan ekspor perlu izin terpisah. |
| Analytics | Tujuan pemrosesan, scope, retensi, minimum cohort, definisi seller/restock, dan performa query plan. Budget dan permission collector terpisah dari read capability. Semua usulan gate Analytics masih berupa desain. |

Serahkan nama konfigurasi dan status terisi atau belum terisi saat review, tanpa nilai secret.
