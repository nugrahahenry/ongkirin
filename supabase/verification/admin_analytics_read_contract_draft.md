# Kontrak draft Admin Analytics

Selaras dengan `AdminAnalyticsView` pada frontend `2312aba`. Usulan agregat server-only, read-only, dan gated per capability sistem/pemasaran. Belum ada migration, route, collector, request Flutter, atau konfigurasi runtime untuk draft ini.

## Envelope dan validasi

Usulan operasi `ADM-ANALYTICS-SYSTEM` dan `ADM-ANALYTICS-MARKETING`. Hanya scope `isolated_demo` yang dibuktikan dari target dan dari allowlist server. Validasi `window_days` dari himpunan 7, 30, 90. Server memilih jendela UTC setengah terbuka `[from,to)` sampai hari lengkap terakhir. Tolak dimensi dan parameter tambahan. Respons no-store dengan watermark/cakupan sumber; kesalahan memakai kode tetap. Semua contoh di bawah sintetis.

```json
{
  "schema_version": 1,
  "scope_label": "isolated_demo",
  "window": {
    "from": "2026-01-01T00:00:00Z",
    "to": "2026-01-08T00:00:00Z",
    "window_days": 7
  },
  "as_of": "2026-01-08T00:00:00Z",
  "data_status": "unavailable",
  "data": {
    "rajaongkir_proxy_p95_ms": { "status": "unavailable", "value": null, "reason": "SOURCE_NOT_READY" },
    "rajaongkir_timeout_rate": { "status": "unavailable", "value": null, "reason": "SOURCE_NOT_READY" },
    "midtrans_terminal": { "status": "unavailable", "value": null, "reason": "SCOPE_NOT_VERIFIED" },
    "critical_skus": { "status": "unavailable", "value": null, "reason": "THRESHOLD_UNAPPROVED" },
    "reserved_skus": { "status": "unavailable", "value": null, "reason": "SCOPE_NOT_VERIFIED" },
    "fulfillment_review": { "status": "unavailable", "value": null, "reason": "SCOPE_NOT_VERIFIED" },
    "funnel": { "status": "unavailable", "value": null, "reason": "SOURCE_NOT_READY" },
    "editorial_clicks": { "status": "unavailable", "value": null, "reason": "SOURCE_NOT_READY" },
    "courier_corridors": { "status": "unavailable", "value": null, "reason": "SOURCE_NOT_READY" },
    "seller_restock_retention": { "status": "unavailable", "value": null, "reason": "COHORT_NOT_DEFINED" }
  }
}
```

Contoh gabungan memaparkan seluruh field. Operasi SYSTEM merespons enam field pertama. MARKETING merespons empat field berikutnya. Field metrik `ready` membawa `value` bertipe sesuai tabel, `reason: null`, dan `source_through` UTC. `unavailable` atau `suppressed` membawa `value: null` dan alasan allowlist. `NO_DENOMINATOR` untuk rasio tanpa populasi. `SMALL_GROUP` untuk supresi. `0` memerlukan pengukuran lengkap dan valid. `as_of` adalah waktu query; snapshot stok/review memakai waktu ini, event historis memakai jendela UTC. Pada kegagalan otorisasi/layanan gunakan `data: null`.

| Field dan tipe `value` | Definisi, sumber dan kesiapan |
| --- | --- |
| `rajaongkir_proxy_p95_ms` number, `rajaongkir_timeout_rate` number 0–1 | Ukur server dari mulai fetch sampai body terbaca atau gagal. Persentil `percentile_cont(0.95)` untuk respons upstream sukses yang durasinya tercatat. Timeout dibagi seluruh request upstream yang dimulai dan punya outcome, tidak menghitung konfigurasi kosong atau request ditolak proxy sebelum fetch. Rasio dan p95 perlu cakupan lengkap. Belum ada sumber latency/outcome persisten. |
| `midtrans_terminal` object `{ paid, expired, paid_ratio }` | Hitung order demo v2 unik yang mencapai outcome terminal terverifikasi pada jendela, dedup terhadap event dan generasi transaksi canonical. `paid_ratio = paid/(paid+expired)`. Deny, cancel attempt, unknown, replay, dan review belum resolusi keluar dari denominator. Tetapkan timestamp outcome dari transition/event yang terverifikasi dan cocok dengan order/session. Identitas/scope demo hosted belum diverifikasi. |
| `critical_skus`, `reserved_skus`, `fulfillment_review` integer | Snapshot SKU aktif demo di ambang stok tersedia, semua SKU demo dengan `reserved_stock > 0`, dan order demo v2 dengan flag review. Metrik SKU menghitung SKU, bukan unit. Ambang menunggu owner; audit invariant sebelum mempublikasikan angka. |
| `funnel` array `{ stage, journeys }` | Cohort journey yang dimulai katalog pada jendela. Gunakan urutan monotonic katalog → detail → keranjang ditambahkan server → v2 lunas. Hanya hitung stage lanjut bila stage sebelumnya dalam journey sama. Butuh attribution key dan window konversi yang disepakati, publikasi setelah cohort matang. Saat ini SPA view dan join order belum terinstrumentasi. |
| `editorial_clicks` array `{ collection, journeys }` | Jumlah journey unik yang melakukan klik valid, dedup per journey/koleksi/hari sebelum agregasi periode, hitung satu kali per journey/koleksi dalam jendela. ID enum `seller-essentials`, `koleksi-hadiah`, `bundling-pilihan`, `saatnya-restock`. Klik SPA belum punya event server. |
| `courier_corridors` array `{ origin_city_code, destination_city_code, courier_code, order_count }` | Order demo v2 lunas, satu kontribusi per order; kode kota dan kurir canonical dari referensi terverifikasi pada snapshot quote/order. Gunakan granularitas kota saja. Selisih coverage atau mapping yang belum terbukti → unavailable. |
| `seller_restock_retention` object `{ eligible, retained, rate }` | Cohort seller yang memenuhi definisi owner dan punya pembelian SKU kategori restock pertama. Retained = punya pembelian lunas kedua atas kategori yang sama dalam 30 hari setelah pertama; ukur hanya cohort yang 30 harinya lengkap. Definisi seller, join minimal dan periode retensi perlu approval. Jangan infer seller dari order atau profil. |

## Skema data dan query plan yang diusulkan

- Simpan metrik request minimal dalam schema privat, misalnya `proxy_observations(occurred_at, operation, outcome, duration_ms)` dengan enum dan rentang tervalidasi. Tanpa URL, lokasi, request body, IP, user agent, token, key, atau raw error. Gunakan indeks waktu untuk jendela. Uji `EXPLAIN (ANALYZE, BUFFERS)` pada DB demo, lalu pertimbangkan agregasi harian bila volume memerlukan. Jika memakai histogram, versioning perlu menandai p95 sebagai estimasi.
- Bayar/expiry, SKU dan review dibaca dari tabel existing via SQL snapshot dengan predicate scope lebih dulu. Dedup event per order dan generasi canonical sebelum agregasi. Riwayat event yang belum lengkap atau lineage belum ada tidak menyalakan metrik. Jangan simpan PII atau provider ID dalam proyeksi analitik.
- Setelah persetujuan pengumpulan, pertimbangkan `journey_stage_events(occurred_at, journey_key, stage, collection_slug?)` di schema privat. `journey_key` acak, dibatasi jendela dan expiry, tanpa email/user ID di event. Bridge checkout sementara harus tervalidasi di server dan memberi paling banyak satu order ke satu journey, dengan supresi sebelum read serta penghapusan otomatis. Seller retention memakai agregasi server di sumber order dengan klasifikasi seller yang disetujui; tidak memerlukan salinan ID seller ke tabel analytics.
- Pertimbangkan rollup privat `daily_metrics(day, cohort_id, metric, dimension_key, count, source_through)` dengan unique key dimensi yang allowlisted. Dimensi koridor tetap agregat. Terapkan ambang kandidat 10 cohort-kontributor unik sebelum ekspor DTO, termasuk complementary suppression jika total bisa mengungkap bucket kecil. Batasi filter, ukuran halaman, horizon, dan kombinasi breakdown untuk mencegah differencing. Ambang dan retensi menunggu owner.
- Schema privat di luar exposed Data API, RLS aktif, tanpa grant tabel/RPC kepada PUBLIC, anon, authenticated. Jalur Edge mengulang auth/session, role dan capability seperti A1, lalu akses RPC terproyeksi service-only dengan search path tetap. Pisahkan izin writer agregasi internal dari read capability. Sebelum implementasi uji grants/RLS negatif, revoked session, scope salah, null vs zero, dedup, nilai interleaving/late-arrival, supresi, dan query budget.

Tidak ada tracking client, ingest, aktivasi hosted, atau persetujuan penggunaan data pemasaran yang menyertai draft ini.
