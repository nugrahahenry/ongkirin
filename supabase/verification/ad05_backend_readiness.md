# AD-05 Backend Admin Contract

Peninjauan dimulai pada basis backend **b4b68f5**. Kontrak v1 siap untuk binding DTO dengan fixture offline. Route A1 lokal adalah `admin-read-v1`. Aktivasi hosted memerlukan verifikasi pada proyek demo dan persetujuan owner.

Sumber pengambilan keputusan: AD-05 v1.0, khususnya Decision Gates, Operation Contract dan Field Allowlist. SHA-256 arsip: AFF5DE5079EE559B8F795C48D9679DD670CC704B5B23C63C13349254246B01BD. A1 hanya ADM-CAP (ADM-AUTH), ADM-STORES dan ADM-PROFILE. A2 menangani katalog. A3 menangani mutasi katalog. A4 menangani pesanan. A5 sign-off.

| Gate | Status | Keputusan dan bukti yang diperlukan |
| --- | --- | --- |
| G02 | Lulus Auth lokal, verifikasi hosted tertahan | Periksa grants, definisi RPC, konfigurasi Auth dan target demo. Owner menetapkan operator demo. Smoke hosted memeriksa sesi dicabut dan role akses sebelum live binding. |
| G03 | Kontrak A1/A2 siap untuk fixture, aktivasi tertahan | Pisahkan audit lama dari kontrak v1. Gunakan scope katalog demo eksplisit, keyset paging dan query SQL snapshot untuk metrik. Buktikan data hosted dan batas akses dahulu. |
| G04 | Keputusan owner | Usulan T=5 inklusif. Harga nol diizinkan pada draft, aktivasi mensyaratkan harga positif. Allowlist gambar kosong hingga origin dan bucket publik disetujui. Category ID authoritative dari DB. |
| G05 | Empat operasi A3 lulus di Supabase lokal | [Uji A3](ad05_stock_concurrency_local.mjs) dengan `--catalog` mencakup checkout bersamaan, konflik revisi, audit, retry dan arsip. Rollout hosted masih tertutup. |
| G06 | Lulus untuk cohort sintetis lokal | Izin ringkasan, daftar dan detail terpisah. Akses PII dan hosted tetap tertutup. |
| G07 | Lulus pada skenario lokal A4 | UI memakai kelompok status consumer. Uji mencakup percobaan gagal, rotasi transaksi, refund, kedaluwarsa dan konflik bukti. |
| G08 | Tujuh skenario Supabase lokal lulus | Runner membuktikan admin 200 dan user biasa 403 pada tiga operasi, serta 401 setelah sesi admin dicabut. Smoke hosted menunggu target demo yang terverifikasi. |
| G09 | Menunggu verifikasi dan persetujuan owner | Data-plane tetap gated. Aktifkan A1 per operasi setelah review, dengan rollback yang bisa diuji. |

## Kondisi admin-audit-v2

Source lokal menggunakan Supabase Auth getUser dengan bearer lalu membaca profiles.role sebagai service role sebelum audit. Response sukses saat ini tak berversi, dengan generated_at, catalog {active, stock, reserved, invalid}, orders {v2, pending, processing, review}, dan integrity {reservation_mismatches, stale_holds, paid_session_mismatches, active_cart_claims, cart_claim_resolution_mismatches}. Response memakai Cache-Control no-store, dan query memakai kolom eksplisit. Kode ini belum mengecek sesi aktif/revocation, konfirmasi akun, scope demo, atau capability per operasi. Delapan query paralel tanpa paging dapat terpotong oleh row limit dan berasal dari snapshot berbeda. Angka orders.pending adalah status payment mentah. Tidak ada metrik lowStock. Pemeriksaan jumlah reservasi hanya satu arah, dan claim paid yang sengaja preserved setelah pergantian generasi keranjang dapat ditandai mismatch.

Probe hosted OPTIONS mengembalikan 204. Itu hanya bukti keterjangkauan. Kode Edge yang terpasang, auth behavior, grants, RLS dan RPC saat ini belum terverifikasi. Lampirkan output metadata dari [ad05_deployed_inventory.sql](ad05_deployed_inventory.sql), bandingkan hash dengan baseline terpasang yang diharapkan, dan review definisi yang berbeda di Dashboard. Cek versi dan konfigurasi JWT dari deployment Edge secara terpisah. SQL ini tidak membaca akun atau baris transaksi. Audit lama tetap operator-only menurut source, tapi cakupannya global. Putuskan apakah dibatasi ke lingkungan demo atau dipensiunkan setelah pengganti operator tersedia. Jangan hubungkan audit lama ke A1.

## G02 Otorisasi dan operator

1. Validasi token proyek dengan verifier Supabase yang mendukung signing key proyek dan Auth getUser. Periksa issuer, expiry, subject dan session_id terverifikasi. Jangan percaya ID aktor, role, scope, atau capability dari body, query, metadata editable maupun UserProfile.isAdmin.
2. Di jalur backend yang membutuhkan akses istimewa, periksa status sesi di Auth dan status pengguna saat permintaan, termasuk hasil konfirmasi, larangan akun, profiles.role, grant capability per operasi, dan scope environment. Gunakan service-only RPC sempit untuk pemeriksaan/pembacaan atomik dengan akses minimal. Jika sesi atau profil tak bisa diperiksa karena sumber sedang down, fail closed dengan 503. Validasi kepemilikan akses consumer tetap melalui RLS existing. Migration 014/015 menolak self-promotion dan memberi ownership row-level untuk transaksi.
3. Setelah approval, owner memilih akun demo terkonfirmasi lewat Auth Dashboard, mencocokkan UUID dan environment secara manual, lalu operator provisioning yang sah memberi role dan grant per operasi lewat jalur administratif yang diaudit. Simpan UUID di data provisioning environment, bukan source. Role admin saja tidak mengaktifkan operasi. Jangan mendaftarkan atau mempromosikan lewat email/domain/metadata klien. Provisioning, revocation dan uji sesi dilakukan di luar fitur Admin Panel.
4. Sesi kosong, kedaluwarsa atau dicabut → 401. Sesi aktif tanpa role atau grant → 403, termasuk replay idempotency setelah capability dicabut. Keputusan resource baru diperiksa sesudah izin. Recheck dalam transaksi sebelum writes maupun penyajian hasil replay, serialisasi dengan revocation terhadap baris otorisasi yang sama. Pada revocation cabut grant dan sesi/refresh sesuai kebutuhan. Logout/revocation refresh token saja tidak membuktikan invalidasi access JWT, sehingga verifikasi session_id terhadap sesi aktif dan expiry yang berlaku wajib diuji. Frontend membuang capability dan cache admin bila menerima 401/403.

## Kontrak baca v1

Semua operasi read mengembalikan schema_version integer 1, operation, scope_label, as_of UTC dari snapshot data atau null, data_status (ready/unavailable), dan data. HTTP 200 ready dapat berisi daftar kosong atau count 0. Kegagalan total memakai error 503 dengan data null. Metrik dalam panel bisa berstatus unavailable dengan value null bila subset bukti belum siap. Contoh [ad05_read_contract_v1.json](ad05_read_contract_v1.json) hanya untuk fixture. Beri no-store pada response. Klien menolak versi yang tidak dikenal.

| Operasi | Request | DTO data |
| --- | --- | --- |
| ADM-CAP | objek kosong | capabilities berisi ID operasi efektif, role dari server. scope_label own. |
| ADM-STORES | objek kosong | items dengan id, name, district, city, province, address_line, rajaongkir_location_id dan packing_weight_grams. scope_label demo. Filter server is_demo IS TRUE dan is_active IS TRUE. Node harus lolos validasi alamat fasilitas approved, coords valid, ID positif dan packing valid. Sort name lalu id. |
| ADM-PROFILE | objek kosong | id, full_name, role profil caller sendiri. scope_label own. Phone dan email dikeluarkan dari A1. Tidak menerima argumen target atau memuat profil orang lain. |
| ADM-METRICS-P | objek kosong | activeProducts dan lowStock, masing-masing {value, status}. scope_label demo. Tambah lowStockThreshold bila disetujui. |
| ADM-CATALOG-L | search, category_id, is_active, is_bundle, cursor, limit | items ProductRow, next_cursor string/null. scope_label demo. |
| ADM-CATALOG-D | id UUID | ProductRow dan revision bila schema revision sudah siap. scope_label demo. |
| ADM-METRICS-O | objek kosong | pendingPayment dan reviewFlag, masing-masing {value, status}. scope_label isolated_demo. |
| ADM-ORDER-L | status_group, cursor, limit | items OrderRow dan next_cursor string/null. scope_label isolated_demo. |
| ADM-ORDER-D | id UUID | OrderRow ditambah subtotal, shipping_cost, courier_etd, dan payment_expires_at bila terbukti valid. scope_label isolated_demo. |
| ADM-PII | id UUID | Disabled. Desain terpisah untuk recipient_name dan shipping_address saja, dengan purpose dan audit, tanpa export. |

ProductRow memakai id, sku, slug, name, description, category_id, price (rupiah integer), weight_grams, unit_label, image_url, stock, reserved_stock, available_quantity, is_active, is_bundle, is_demo. Field legacy seperti SKU, kategori dan berat dapat null bila DB menyatakan kosong. Integrity flag eksplisit untuk data bermasalah. Image null jika URL belum approved atau legacy tidak valid. OrderRow memakai id, invoice_number, status, payment_status, fulfillment_review, total, courier_name, courier_service, checkout_version, created_at, status_kind dan status_group. Semua respons order default menghilangkan PII, user ID, token, URL pembayaran, raw payload, merchant/provider transaction ID. Field eksternal tak dikenal diperlakukan sebagai data tidak terverifikasi, bukan diisi nilai buatan.

### Scope, pagination dan metrik

- Scope katalog demo selalu ditentukan di server dengan is_demo IS TRUE, termasuk draft dalam list/detail. Non-demo ditutup. Validasi UUID, boolean ketat, search maksimal 100 karakter setelah trim, limit integer 1–100 dengan default 25. Search literal terparameterisasi, normalisasi yang sama untuk filter dan paging.
- List katalog pakai ORDER BY created_at DESC, id DESC. Order list memakai sort identik dalam cohort. Gunakan batas keyset (created_at, id) < (last_created_at, last_id), query limit + 1 dan sisakan next_cursor hanya bila ada halaman lanjutan. Cursor opaque dan berintegritas, berisi versi, operasi, identitas caller, scope, filter ternormalisasi, limit, sort, tuple terakhir dan expiry. Ketidakcocokan cursor dengan request 422 generik. Scope dikunci lagi di SQL. No identity/scope resource leak. Keyset stabil untuk timestamp sama dan INSERT baru di depan cursor, tapi update filter di antaranya dapat mengubah keanggotaan. Jika UI butuh snapshot lintas halaman, kontrak selanjutnya perlu snapshot server.
- Metrik dihitung dengan SQL aggregate exact di snapshot yang sama per panel, tanpa sampling atau page size. activeProducts adalah count baris aktif dalam scope. lowStock adalah count produk aktif dengan 0 ≤ stock - reserved_stock ≤ T. Sinyal unavailable bila T belum disetujui atau ada data inventori invalid yang mencegah hitung exact. Jangan imputasi nol. pendingPayment adalah count status_group pending dari classifier terverifikasi dalam scope. Bila classifier tak mempunyai bukti yang dibutuhkan untuk menentukan kategori, metrik unavailable. reviewFlag adalah count fulfillment_review IS TRUE, termasuk pesanan dengan status apa pun. reviewFlag tidak bergantung pada classifier dan tetap bisa tersedia walau pendingPayment unavailable. scope dan as_of harus ditampilkan sebelum angka katalog dan order dibandingkan.
- category_id wajib referensi authoritative ke public.product_categories, diverifikasi aktif saat create/edit maupun aktivasi. Label atau slug dari UI tidak menggantikan ID. Referensi historis null/inaktif tetap terlihat dengan status data.
- Gambar default allowlist kosong. Setelah owner membuktikan bucket, izinkan hanya URL HTTPS dari origin Storage yang eksplisit, path public bucket approved dengan path segmen kanonis. Tolak arbitrary URL, redirect, query/fragment, path traversal/encoding ambigu, userinfo, host alternatif, URL bertanda tangan dan objek private. Jangan mengambil gambar dari URL masukan dengan fungsi Edge. Placeholder dipakai saat URL tidak lolos.

## G05 Mutasi katalog

[Operasi katalog A3](../functions/README.md#admin-catalog-write-v1) diuji pada stack
disposable 28 migration. Buat draf serentak dengan key identik menghasilkan satu
produk. Edit parsial mempertahankan metadata lain. Aktivasi draf harga nol,
perubahan dengan revisi lama dan arsip yang terhalang reservasi atau bundel aktif
ditolak. Buat, edit, aktivasi, arsip dan aktivasi ulang menghasilkan lima baris
audit katalog meski ada retry. Fingerprint dan nama field disimpan tanpa teks
bebas. Akses operasi ini dibatasi ke SKU demo tunggal. Gambar baru tetap tertutup
hingga ada allowlist asal dan bucket yang disetujui.

Mode `--catalog --dart-client` juga memverifikasi adaptor Flutter dengan sesi
Auth lokal dan endpoint Edge. Draf harga nol dikirim dua kali dengan kunci
sama, satu SKU muncul di katalog. Edit harga, restock dengan retry, aktivasi
dan arsip berhasil. Pembacaan terakhir menunjukkan produk nonaktif dengan
stok fisik tujuh. Fixture Dart tidak menjalankan browser atau provider.

[ADM-STOCK lokal](../functions/README.md#admin-stock-v1) memakai satu baris audit privat per perubahan
sebagai bukti idempotensi. Kolom bertipe menyimpan target, kode alasan, dan revisi awal
untuk perbandingan persis. Kunci unik mencakup operator, produk dan UUID permintaan.
Tabel khusus operasi ini hanya menerima SKU demo. Riwayat tidak kedaluwarsa otomatis.
Retensi dan allowlist alasan hosted menunggu persetujuan owner.

Uji disposable PostgreSQL 17 dengan Auth dan Edge lokal pada 27 migration menunjukkan tiga
penantian lock melalui `pg_blocking_pids`. Restock 4 → 9 disusul checkout satu unit menghasilkan
9 fisik, 1 reservasi, 8 tersedia. Pada urutan sebaliknya, revisi lama ditolak 409 dengan
4 fisik, 1 reservasi, 3 tersedia dan nol audit. Retry serentak menghasilkan satu audit.
Dua POST Edge dengan kunci identik juga memberi satu `applied` dan satu `replayed` dengan
korelasi sama. Pengulangan request lama setelah restock berikutnya mempertahankan stok
terbaru. Fixture memakai quote sintetis dan memanggil `commit_checkout_v2` langsung.
Stack uji menggunakan salinan lokal SDK Supabase JS 2.112.3 dari cache untuk import Edge.
Preflight A1–A3 lulus. Simulasi grant INSERT audit ke authenticated membuat preflight A3
gagal dan rollback mengembalikan hasil lulus.

Validasi request per operasi di server. Tolak expected_revision pada create serta unknown fields, reserved_stock, is_bundle dan is_demo di semua mutasi. Rupiah bilangan bulat nonnegatif dalam batas integer aman transport. Berat integer gram positif dalam batas kolom. Reject float, coercion string, overflow dan string kosong pada field wajib. Target stock integer nonnegatif dalam batas kolom. Normalisasi SKU/slug dan validasi constraint unik. is_active boolean ketat. Gunakan kode alasan terstruktur dari allowlist owner untuk stock/visibility.

| Operasi | Request allowlist selain idempotency_key | Aturan |
| --- | --- | --- |
| ADM-CREATE | sku, slug, name, description, category_id, price, weight_grams, unit_label | Identitas/scope dibuat server, demo draft stock 0, is_bundle false, is_active false. |
| ADM-EDIT | id, name, description, category_id, price, weight_grams, unit_label, expected_revision | Metadata saja. Field opsional yang tidak dikirim tetap sama. SKU, slug, stok dan aktivasi punya aturan sendiri. Tolak harga nol untuk produk aktif. |
| ADM-STOCK | id, target_stock, reason, expected_revision | Lock row produk, re-read reserved_stock, cek target_stock ≥ reserved_stock dalam transaksi. Jangan lepas stok held. |
| ADM-ACTIVE | id, is_active, reason, expected_revision | Archive/reactivate via is_active. Block archive dependency aktif dalam transaksi, koordinasikan kunci dependency dengan editor bundle. Block reactivation bila kategori/berat/harga/syarat penjualan gagal. |

Lock produk dan dependency dengan urutan deterministik yang sesuai dengan checkout/reconciliation. expected_revision opaque monotonic per produk dan berubah pada metadata maupun stok/reservasi yang relevan. Validasi CAS di bawah lock. Revision stale, target stock di bawah reserved atau dependency conflict → 409. Tidak ada hard delete, perubahan snapshot pesanan, atau pelepasan reservasi akibat archive. Reaksi quote lama mengikuti existing checkout revalidation. Bundle authoring di luar scope ini.

Idempotency key UUID persisten pada namespace environment/scope + actor + operation + target, dengan namespace create tetap. Simpan fingerprint input tervalidasi yang kanonis termasuk revision, hasil autoritatif versi v1, dan status. Authorize sebelum baca replay. Same key + payload sama → snapshot hasil original, tanpa ulang write/audit. Key sama + payload berbeda → 409. Persist idempotency, perubahan row dan satu audit entry dalam transaksi. Definisikan retention bersama owner, key kedaluwarsa tidak boleh diam-diam menjalankan write lagi. Audit append-only internal dengan correlation ID, UUID aktor menurut policy internal, action, target, waktu, revision, reason code dan perubahan field allowlist. Jangan simpan kontak, token, request asli atau payload pembayaran dalam audit. Response setelah commit {outcome, correlation_id, authoritative_row, revision}; outcome applied/replayed.

## G06–G07 Order lintas user dan classifier

Panel Flutter lokal memakai [admin-orders-read-v1](../functions/README.md#admin-orders-read-v1).
Hanya checkout v2 yang ditandai oleh pemilik fixture di tabel privat
`demo_order_cohort` serta memiliki pemilik yang sama dengan checkout request
yang masuk ke semua proyeksi. Migration tidak menambahkan operator atau anggota
cohort. Pencabutan izin daftar menolak penggunaan ulang cursor. Kegagalan
membaca detail tidak menampilkan data lama sebagai pengganti.

Pada stack PostgreSQL lokal dengan 29 migration, [runner A4](ad05_orders_local.mjs)
membuktikan pembatasan empat checkout menjadi tiga, RLS owner-only, 401 sesi
dicabut, 403 tanpa izin, 404 seragam dan 422 jika limit/filter cursor berubah.
Tiga timestamp identik tetap menghasilkan tiga halaman berbeda. Adaptor Dart
membaca metrik, daftar, filter dan rincian melalui Auth dan Edge lokal.
SDK Supabase JS 2.112.3 yang sudah tersedia di cache dipakai untuk import di
salinan uji. Tidak ada kredensial atau ID transaksi yang perlu dibagikan.

### Bukti integrasi lokal

Baseline backend `fe4e8c5`, Flutter `a569c6e`. Empat preflight metadata
A1–A4 lulus. Advisor tetap melaporkan dua `auth_rls_initplan` pada addresses
dan cart_items serta `function_search_path_mutable` pada set_updated_at.
Perubahan kebijakan consumer dan fungsi lama tidak termasuk dalam A4.

| Verifikasi | Hasil |
| --- | --- |
| Runner Docker `--orders --dart-client` | Lulus dengan Auth, Edge, RPC dan adaptor Flutter melalui loopback. Tiga reservasi berakhir pada status consumed, held dan released yang sama sebelum dan setelah pembacaan. |
| `flutter test --no-pub` | 272 lulus termasuk 5 tes widget pesanan A4. Uji 320 dan 1440 piksel memakai HTTP fixture, terpisah dari smoke adaptor terhadap Supabase. |
| `node --test` atas `test/*.test.mjs` | 60 lulus termasuk validasi cursor, penolakan hosted, proyeksi field dan metrik null. |
| `flutter analyze --no-pub` pada 10 target | Bersih. |
| `flutter build web --release --no-pub --no-web-resources-cdn -t lib/main_admin_local.dart` dengan define lokal | Build JavaScript berhasil. Dry run Wasm memperingatkan kompatibilitas plugin web. Belum ada validasi interaktif Chrome atau deploy hosted. |

### Batas aktivasi hosted

Status berasal dari snapshot database. Pembayaran lunas memerlukan sesi
terminal dengan ID transaksi yang cocok dengan ledger, event applied dengan
nominal yang sama dan status capture atau settlement. Replay duplikat dan deny
sebelumnya tidak mengalahkan rotasi transaksi yang valid. Bukti ambigu masuk
kelompok review. Jika hitungan pending tidak dapat dipastikan, hasilnya
unavailable/null. Jumlah flag pengiriman hanya menghitung flag eksplisit.
Simulasi memakai RPC E3 lokal tanpa jaringan provider. Fungsi Admin hanya
membaca hasil dan tidak mengubah status, stok, reservasi atau pembayaran.

Tujuan yang diusulkan adalah baca kesehatan checkout demo dan diagnosis status order demo saja. Cohort harus berasal dari proyek demo yang terisolasi dan bukti lineage, atau marker cohort immutable yang ditulis server saat commit dalam fase baru. Jangan infer dari field is_demo yang kosong, status Sandbox, store terkait sekarang, atau katalog saat ini. Sebelum scope terbukti, semua operasi order cross-user tetap disabled. Perlu grant terpisah untuk aggregate, list, detail dan PII. PII memerlukan purpose yang approved dan audit akses per request, tanpa export. Grant aggregate tidak memberi detail. Default semua lintas user gated.

Review mendahului klasifikasi bila fulfillment_review true, pembayaran refunded, bukti/status tak dikenal, atau subtotal + ongkir tidak cocok total. Pending/pending terverifikasi tetap pending sesuai classifier consumer. Resumability unknown tidak memberi tombol pembayaran. Failed baru masuk pending/attemptFailed bila bukti resumable aktual true. Terminal cancellation memerlukan bukti cancellation dan resumability false yang diketahui. Paid/capture/settlement terverifikasi mengikuti order processing/shipped/completed sesuai mapping consumer. Gunakan status canonical dari order dan evidence backend yang selaras dengan generasi sesi terbaru dan transaksi yang diterima setelah rotation. Jangan membaca attempt deny lama sebagai final bila capture yang sah menyusul. Evidence lama, missing atau kontradiktif yang mengubah klasifikasi → review. Current consumer OrderDetail memiliki classifier, tetapi PaymentSnapshot.canResume selalu false dan OrderSummary belum memberi evidence sesi terbaru. Consumer defaults tidak cukup untuk keputusan A4. Uji paritas sebelum binding, termasuk pending tanpa resumability, failed true/false/unknown, cancelled unknown, review precedence, perubahan transaction ID, dan duplikat capture. ADM read tidak memanggil RajaOngkir/Midtrans, tidak merekonsiliasi, dan tidak menandai lunas.

## G08 Sanitasi error

Response v1 error berisi code dari allowlist, request correlation ID generik, data_status unavailable, data null, dan pesan singkat tetap. Jangan teruskan error dari DB, provider atau SDK, input mentah, nomor order, cursor, UUID caller, nama role internal atau petunjuk keberadaan resource. Log observability memakai code/status dan correlation ID. 401 dan 403 diberikan sebelum lookup target. 404 tidak membedakan resource hilang dan di luar scope bagi caller berizin.

| HTTP | Code | Kondisi |
| --- | --- | --- |
| 401 | AUTH_REQUIRED | Sesi kosong, invalid, expired atau sudah dicabut |
| 403 | OPERATION_NOT_ALLOWED | Caller valid tanpa izin operasi |
| 404 | RESOURCE_NOT_FOUND | Resource hilang/di luar scope untuk caller berizin |
| 409 | CONFLICT | Revision, idempotency atau invariant berbenturan |
| 422 | INVALID_REQUEST | Bentuk, field, filter, cursor, atau validasi input gagal |
| 429 | RATE_LIMITED | Batas per caller/operasi. Pakai Retry-After yang dibatasi bila bisa ditentukan |
| 503 | DATA_UNAVAILABLE | Auth/check/query backend tidak dapat dipercaya, retry bila layanan pulih |

## G09 Rencana perubahan dan rollback

1. Ambil inventaris metadata hosted dan bandingkan RLS/grants/definisi function dengan repo. Catat versi Edge, auth konfirmasi/revocation dan akses sah/ditolak di proyek demo. Pastikan cohort produk dan sumber fasilitas store. Owner menyetujui provisioning dan aktivasi A1 secara terpisah setelah bukti ditinjau.
2. Diff A1 yang diusulkan adalah service-only RPC/helper sempit untuk capability/sesi plus SQL read projection dan Edge entry point berversi untuk tiga ADM. Restrict EXECUTE dari PUBLIC/anon/authenticated. Edge memetakan caller dari token. Frontend adapter A1 mengikuti fixture v1 dan default disabled. Consumer RLS, checkout/reconciliation, feature gates lain dan deployment audit lama tidak disentuh oleh perubahan kandidat A1. A2 berikutnya menambah query aggregate/page dan role grant terpisah. A3 menambah revision, idempotency, audit dan prosedur mutasi. A4 memerlukan scope marker yang disetujui atau bukti proyek demo terisolasi.
3. Sebelum deploy simpan artefak versi Edge, daftar grants/capability dan baseline consumers. Jalankan negative auth/RLS/pagination serta smoke admin/user, regresi buyer, dan tes concurrency pada lingkungan demo, dengan pembayaran Sandbox hanya bila owner menyetujui. Rilis per capability. Jika gagal, matikan feature gate, cabut capability ADM terkait, rollback Edge ke artefak sebelumnya atau nonaktifkan endpoint baru, dan kembalikan grants/definisi administrative via forward migration yang direview. Pertahankan ledger dan data yang sudah ada. Verifikasi ulang buyer flow dan akses ADM yang ditolak. Tidak ada migration repair atau reset.

## Catatan pengujian

| Target | Hasil aktual |
| --- | --- |
| `node --test 'test/*.test.mjs'` | 25 lulus, 0 gagal. Suite mencakup kontrak audit, idempotency dan reconciliation. |
| `flutter test --no-pub --reporter expanded` | 71 lulus, 0 gagal. Run berhasil dengan akses lock/cache SDK setelah sandbox standar menolak lockfile. Meliputi test model, controller dan widget dengan fixture. |
| `psql -X -w -v ON_ERROR_STOP=1 -f …` pada PostgreSQL 18.4 loopback | Seluruh 24 migration diterapkan ke ongkirin_ad05_disposable dengan stub auth.users/auth.uid dan role API. [Fixture](ad05_local_fixture.sql) lulus. Account terkonfirmasi dengan admin role dikenali. Account admin belum terkonfirmasi, akses role write, akses payload pembayaran dan RPC checkout langsung ditolak. Anonymous hanya melihat katalog aktif. Buyer melihat profil/alamat/keranjang miliknya dan admin tidak bisa membaca milik buyer. |
| `psql` inventaris read-only pada database disposable yang sama | 21/21 tabel memiliki RLS. Eksekusi commit, apply verified payment dan finalize dibatasi ke service_role pada role API yang diperiksa. |
| Dua sesi `psql`, [skenario konkurensi E3](e3_idempotency_concurrency_test.md) | Sesi B benar-benar menunggu sesi A menurut pg_blocking_pids. Quote lain dengan key sama → E3_IDEMPOTENCY_CONFLICT. Retry quote asli mengembalikan order asli. Tepat satu order dan satu reservation. Buyer memiliki akses order/item/invoice, admin non-owner menerima nol baris. |
| `psql` service_role, `apply_verified_payment_v2` pada order fixture | deny → ignored dengan stok held, capture dengan provider transaction ID baru → applied, kirim ulang event yang sama → duplicate. Order processing/paid, sesi terminal, reservation dan cart claim consumed satu kali, stok 4 → 3 dan reserved_stock 0. |
| `curl` OPTIONS ke Edge hosted | HTTP 204. Dashboard Supabase ditolak oleh saved origin policy, sehingga SQL hosted, deployed grants/RLS/definisi dan versi Edge tidak bisa diverifikasi dari sesi ini. |

Tes database awal memakai quote dan event sintetis, termasuk ID lokasi, tanpa memanggil provider. E2E consumer melalui Edge hosted, Midtrans Sandbox, dan browser belum dijalankan dalam review ini. Endpoint ADM v1 ditambahkan setelah pengujian awal ini. Bukti runtime A1 tercatat di bawah. Tidak ada deploy, provisioning, aktivasi, perubahan RLS/privilege remote, akses PII atau transaksi provider dalam review awal.

Hash definisi PostgreSQL 18.4 disposable untuk pembanding. Bila versi server atau deparser berbeda dan hash tidak cocok, tinjau definisinya sebelum menyimpulkan drift.

| Rutinitas | SHA-256 pg_get_functiondef |
| --- | --- |
| public.is_admin | 8e23a74854993c0cc136f11c3d0e643829294b7b38e2667d261ea9cb5b9d3e67 |
| public.handle_new_user | 80ad639c77d45fa382b43a231d91feb116119d518af69d1b36cdf7beb9da1f05 |
| public.commit_checkout_v2 | adff40f81dbc7a3e268b327720ed9505ddf3ac7b754a50e9f1c70b42e19011e1 |
| public.apply_verified_payment_v2 | 4c14cd05e236a12eb479689dd904dec343c5961e62dfc131cbfbd60f584b3ba2 |

## Implementasi A1 lokal

Migration `20261226070739_ad05_admin_read_v1.sql` menambahkan RPC baca yang
dibatasi ke `service_role`, helper pada schema privat, dan dua allowlist kosong.
Transport serta gate ada pada [admin-read-v1](../functions/README.md#admin-read-v1).
Otorisasi memakai expiry token, user dan session ID yang cocok, `auth.sessions.not_after`,
konfirmasi email dan ban, serta role dan capability DB terkini. Verifikasi per request
memakai snapshot database, sehingga revocation berlaku untuk request berikutnya
yang membaca snapshot setelah revocation commit. Setting Auth timebox dan inactivity
proyek perlu diverifikasi saat smoke demo karena baris sesi dapat bertahan sampai
refresh walaupun kebijakan sesi hosted sudah berakhir.

Jalankan `node --test test/*.test.mjs` untuk suite offline. Pada PostgreSQL
disposable loopback bernama `ongkirin_ad05_disposable`, siapkan stub `auth.uid()`,
`auth.users` dan `auth.sessions` dengan kolom yang dibaca migration. Terapkan
migration repo, lalu jalankan `ad05_local_fixture.sql` dan
[ad05_admin_a1_local.sql](ad05_admin_a1_local.sql) dengan `psql -X -v ON_ERROR_STOP=1 -f`.
Uji SQL mencakup grants tertutup, role/capability, scope toko, profil sendiri,
dan sesi dicabut. Stub Auth dan test handler Node dipakai di lokal. Smoke
Supabase Auth serta Edge gateway yang terpasang masih menjadi gate demo hosted.

## Bukti smoke Supabase lokal dan gate demo hosted

Commit `8c78686` diuji lewat Supabase CLI 3.7.0, Docker Linux 29.7.2 dan
Edge Runtime 1.82.0. Seluruh 25 migrasi berhasil jalan dalam stack disposable.
Runner membuat sesi melalui Auth lokal sungguhan. Ketiga operasi mengembalikan
200 untuk admin dan 403 untuk buyer. Profil admin cocok dengan ID caller.
Daftar toko hanya memuat fixture yang disetujui dalam scope demo. Token admin
yang sama menerima `401 AUTH_REQUIRED` setelah logout. Kedua sesi fixture sudah
tidak ada pada pemeriksaan database. Stack dan fixture sementara dibersihkan.

SDK Supabase JS 2.121.0 dibundel dari paket terverifikasi hanya di workdir uji
karena trust store container menolak sertifikat npm. Validasi TLS tetap aktif.
Source repository yang diuji tetap pada `8c78686`.

1. Verifikasi identitas proyek hosted demo dan akses yang sesuai. Sampai tahap ini selesai, status A1 hosted tertahan.
2. Untuk proyek demo tersebut, jalankan [SQL preflight A1](ad05_a1_database_preflight.sql) sebelum dan sesudah migrasi yang disetujui. Sebelum instalasi A1, objek A1 bisa tercatat belum ada. Setelah instalasi, `database_checks_pass` harus `true`. Selidiki selisih hash fungsi dengan membandingkan definisi yang dipasang terhadap baseline dan versi PostgreSQL.
3. Periksa konfigurasi Auth dan Edge pada demo. Pastikan `ongkirin_admin` tidak diekspos di pengaturan Data API. Siapkan operator dan toko yang hanya dipakai untuk demo setelah ada persetujuan. Jalankan runner dengan sesi Auth asli, lalu verifikasi gate kembali tertutup bila smoke gagal.

SQL preflight hanya membaca katalog PostgreSQL. Hasil metadata tidak menjadi
bukti health Edge, kecocokan issuer, atau penegakan revocation hosted.

Preflight lulus pada PostgreSQL 18 disposable setelah 25 migrasi. Ia gagal
sebelum migrasi A1, saat `PUBLIC` diberi `EXECUTE`, saat `authenticated`
mendapat grant kolom allowlist, dan saat `auth.sessions.not_after` hilang.
Ketiga simulasi drift dibatalkan dan hasil baseline kembali lulus.

| RPC A1 | SHA-256 definisi dengan line ending LF pada PostgreSQL 18 |
| --- | --- |
| `public.admin_read_v1(uuid,uuid,text)` | `f8d8d3060795e81d40bf47b5538b8349d6a68c77a402cecee1c997fb3c90f9b1` |
| `ongkirin_admin.read_a1(uuid,uuid,text)` | `86be079d170fcff73a46a6e16411d0a36e574b08b04bb70dbd20875c7fdbbeb5` |
