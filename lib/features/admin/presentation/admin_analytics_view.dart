import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/formatting/formatters.dart';
import '../../../core/widgets/studio_hero_banner.dart';
import '../../../data/models/admin_read.dart';
import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_tokens.dart';

String _percent(int n, int total) =>
    total == 0 ? '—' : NumberFormat('0.#%', 'id_ID').format(n / total);

String _range(DateTime end, int days) {
  final first = end.subtract(Duration(days: days));
  final last = end.subtract(const Duration(days: 1));
  final date = DateFormat('dd/MM/yyyy');
  return '${date.format(first)} – ${date.format(last)} UTC';
}

class AdminAnalyticsView extends StatelessWidget {
  const AdminAnalyticsView({
    super.key,
    required this.phase,
    this.onRetryPreview,
    this.onDaysChanged,
    this.system,
    this.marketing,
    this.days = 7,
    this.canReadSystem = false,
    this.canReadMarketing = false,
  });
  final AdminReadPhase phase;
  final VoidCallback? onRetryPreview;
  final ValueChanged<int>? onDaysChanged;
  final int days;
  final AdminSystemMetrics? system;
  final AdminMarketingMetrics? marketing;
  final bool canReadSystem;
  final bool canReadMarketing;

  @override
  Widget build(BuildContext context) {
    final health = system;
    final sales = marketing;
    final end = health?.through ?? sales?.through;
    final denied = phase == AdminReadPhase.denied;
    // Two parallel reads can straddle midnight UTC. Never combine different windows.
    final differentDays =
        sales != null && health != null && sales.through != health.through;
    if (phase != AdminReadPhase.ready || end == null || differentDays) {
      return AdminStatePanel(
        phase: phase == AdminReadPhase.ready ? AdminReadPhase.error : phase,
        title: denied
            ? 'Akses analitik terbatas'
            : phase == AdminReadPhase.loading
            ? 'Memuat analitik'
            : 'Analitik belum tersedia',
        message: denied
            ? 'Hubungi pengelola untuk meminta akses laporan.'
            : differentDays
            ? 'Periode laporan berubah. Muat ulang untuk menyamakan tanggal.'
            : '',
        actionLabel: denied ? null : 'Muat ulang',
        onAction: denied ? null : onRetryPreview,
      );
    }
    final settled = health == null ? 0 : health.paid + health.expired;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioHeroBanner(
          key: const ValueKey('admin-analytics-studio-hero'),
          eyebrow: 'Kinerja Toko',
          eyebrowIcon: Icons.insights_rounded,
          title: 'Analitik',
          subtitle:
              'Pantau tren penjualan, konversi belanja, dan kesehatan layanan toko.',
          smallBackgroundAsset:
              'assets/hero_studio_preview/bg-admin-analytics-landscape-768.webp',
          largeBackgroundAsset:
              'assets/hero_studio_preview/bg-admin-analytics-landscape-1536.webp',
          backgroundAlignment: const Alignment(0.85, 0.0),
          typography: StudioHeroTypography.frostedPlate,
          contentMinHeightCompact: 136,
          contentMinHeightTablet: 162,
          contentMinHeightDesktop: 184,
          copyWidthFraction: 0.46,
          hugCopyWidth: true,
          metaChips: [
            if (onRetryPreview != null)
              StudioHeroMetaChip(
                icon: Icons.refresh_rounded,
                label: 'Muat ulang',
                emphasized: true,
                onTap: onRetryPreview,
              ),
          ],
        ),
        const SizedBox(height: 14),
        _AnalyticsToolbar(
          days: days,
          rangeLabel: _range(end, days),
          onDaysChanged: onDaysChanged,
        ),
        const SizedBox(height: 12),
        if ((canReadSystem && health == null) ||
            (canReadMarketing && sales == null)) ...[
          AdminNoticeBanner(
            title: health == null
                ? 'Data sistem belum tersedia'
                : 'Data penjualan belum tersedia',
            message: 'Muat ulang untuk mencoba kembali.',
            icon: Icons.info_outline,
            tone: AdminPillTone.warning,
          ),
          const SizedBox(height: 12),
        ],
        _Grid(
          children: [
            if (sales != null) ...[
              _Metric(
                'Penjualan produk',
                OngkirinFormatters.idr(sales.sales),
                '${sales.paidOrders} pesanan lunas, di luar ongkir',
                Icons.storefront_outlined,
                AdminTokens.teal,
              ),
              _Metric(
                'Konversi checkout',
                _percent(sales.converted, sales.checkouts),
                sales.checkouts == 0
                    ? 'Belum ada checkout'
                    : '${sales.converted} dari ${sales.checkouts} pesanan lunas',
                Icons.shopping_bag_outlined,
                AdminTokens.infoFg,
              ),
            ],
            if (health != null) ...[
              _Metric(
                'Pembayaran berhasil',
                _percent(health.paid, settled),
                settled == 0
                    ? 'Belum ada hasil akhir'
                    : '${health.paid} lunas · ${health.expired} kedaluwarsa',
                Icons.payments_outlined,
                AdminTokens.successFg,
              ),
              _Metric(
                'Perlu ditinjau',
                '${health.review}',
                'Pesanan bertanda saat ini',
                Icons.flag_outlined,
                AdminTokens.warningFg,
              ),
            ],
          ],
        ),
        if (sales != null) ...[
          const SizedBox(height: 16),
          _ShoppingReport(sales: sales, days: days),
        ],
        if (health != null) ...[
          const SizedBox(height: 16),
          _Grid(
            maxColumns: 2,
            children: [
              _Panel(
                'Pembayaran',
                Icons.credit_card_rounded,
                'Hanya pembayaran dengan hasil akhir terverifikasi.',
                [
                  _Bar('Lunas', health.paid, settled, AdminTokens.teal),
                  _Bar(
                    'Kedaluwarsa',
                    health.expired,
                    settled,
                    AdminTokens.warningDot,
                  ),
                ],
              ),
              _Panel(
                'Persediaan',
                Icons.inventory_2_outlined,
                'Kondisi stok saat laporan dimuat.',
                [
                  _Fact(
                    health.threshold == null
                        ? 'Stok menipis'
                        : 'Tersedia ≤ ${health.threshold} unit',
                    health.critical == null ? '—' : '${health.critical} SKU',
                  ),
                  _Fact('Dengan reservasi', '${health.reserved} SKU'),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          _Panel(
            'Kesehatan layanan',
            Icons.speed_rounded,
            'Waktu respons P95 selama $days hari terakhir. Sebanyak 95% permintaan yang berhasil selesai dalam waktu ini atau lebih cepat.',
            [
              _Fact(
                'Respons Admin · ${health.requests} permintaan',
                health.latency == null ? '—' : '${health.latency} ms',
              ),
              _Fact(
                'Cek Ongkir · ${health.shipments} permintaan',
                health.shippingLatency == null
                    ? '—'
                    : '${health.shippingLatency} ms',
              ),
              _Fact(
                'Cek Ongkir melewati batas waktu',
                _percent(health.timeouts, health.shipments),
              ),
              if (health.shipments == 0)
                const Text(
                  'Belum ada sampel Cek Ongkir untuk periode ini.',
                  style: AdminTokens.sectionSubtitleStyle,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ShoppingReport extends StatefulWidget {
  const _ShoppingReport({required this.sales, required this.days});
  final int days;
  final AdminMarketingMetrics sales;
  @override
  State<_ShoppingReport> createState() => _ShoppingReportState();
}

class _ShoppingReportState extends State<_ShoppingReport> {
  bool _useScenario = false;

  @override
  Widget build(BuildContext context) {
    final data = widget.sales;
    final example = data.scenario;
    // Empty or privacy-suppressed shop data must never select example totals.
    final scenario = example != null && _useScenario;
    final steps = scenario ? example.funnel : data.funnel;
    final clicks = scenario ? example.collections : data.collections;
    final routes = scenario ? example.corridors : data.corridors;
    final repeat = scenario ? example.retention : data.retention;
    const labels = [
      'Seller Essentials',
      'Koleksi Hadiah',
      'Bundling Pilihan',
      'Saatnya Restock',
    ];
    const stages = ['Katalog', 'Detail produk', 'Keranjang', 'Pembelian lunas'];
    final ranking = [0, 1, 2, 3];
    if (clicks != null) {
      ranking.sort((i, j) {
        final order = clicks[j].compareTo(clicks[i]);
        return order != 0 ? order : i.compareTo(j);
      });
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (example != null) ...[
          AdminCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AdminTokens.mintSoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AdminTokens.mintBorder),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.query_stats_rounded,
                            size: 18,
                            color: AdminTokens.tealDark,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Flexible(
                          child: Text(
                            'Aktivitas belanja',
                            style: AdminTokens.sectionTitleStyle,
                          ),
                        ),
                      ],
                    ),
                    _SegmentedToggle<bool>(
                      value: scenario,
                      items: const [
                        _SegmentOption(
                          value: false,
                          label: 'Data toko',
                          icon: Icons.storefront_rounded,
                        ),
                        _SegmentOption(
                          value: true,
                          label: 'Skenario',
                          icon: Icons.science_outlined,
                        ),
                      ],
                      onChanged: (option) =>
                          setState(() => _useScenario = option),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  scenario
                      ? 'Contoh dengan ${example.funnel.first} kunjungan sintetis. Angka contoh terpisah dari penjualan dan filter tanggal.'
                      : 'Setiap kunjungan dihitung sekali per sesi per hari. Kelompok kecil disembunyikan untuk menjaga privasi.',
                  style: AdminTokens.sectionSubtitleStyle,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        _Grid(
          maxColumns: 2,
          children: [
            _Panel(
              'Perjalanan belanja',
              Icons.filter_alt_outlined,
              'Dari kunjungan katalog hingga pembayaran terverifikasi.',
              [
                if (steps != null) ...[
                  for (final (i, label) in stages.indexed)
                    _Bar(
                      label,
                      steps[i],
                      steps.first,
                      AdminTokens.teal,
                      value: '${steps[i]} · ${_percent(steps[i], steps.first)}',
                    ),
                  _Insight(
                    Icons.check_circle_outline_rounded,
                    '${steps.last} dari ${steps.first} kunjungan berakhir dengan pembayaran.',
                  ),
                ] else
                  const _Empty(
                    'Belum cukup kunjungan untuk menampilkan semua tahap.',
                  ),
              ],
            ),
            _Panel(
              'Performa koleksi',
              Icons.collections_bookmark_outlined,
              'Diurutkan menurut jumlah kunjungan unik yang membuka koleksi.',
              [
                if (clicks != null) ...[
                  for (final i in ranking)
                    _Bar(
                      labels[i],
                      clicks[i],
                      clicks[ranking.first],
                      AdminTokens.infoDot,
                    ),
                  _Insight(
                    Icons.insights_rounded,
                    clicks[ranking.first] == clicks[ranking[1]]
                        ? 'Beberapa koleksi berbagi peringkat teratas.'
                        : '${labels[ranking.first]} paling sering dibuka.',
                  ),
                ] else
                  const _Empty(
                    'Belum cukup kunjungan untuk membandingkan koleksi.',
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          scenario
              ? 'Skenario pengiriman dan retensi'
              : 'Pengiriman dan retensi',
          style: AdminTokens.sectionTitleStyle,
        ),
        const SizedBox(height: 6),
        Text(
          scenario
              ? 'Contoh 7 hari dari kelompok pesanan sintetis yang terpisah dari perjalanan belanja.'
              : 'Pesanan lunas sejak toko terdaftar untuk analitik. Kelompok kecil dan data yang belum lengkap disembunyikan.',
          style: AdminTokens.sectionSubtitleStyle,
        ),
        const SizedBox(height: 12),
        _Grid(
          maxColumns: 2,
          children: [
            _CityRoutes(routes),
            _RepeatPurchases(
              repeat,
              cohortRange: scenario
                  ? null
                  : _range(
                      data.through.subtract(const Duration(days: 30)),
                      widget.days,
                    ),
            ),
          ],
        ),
      ],
    );
  }
}

// Only verified BPS city codes get names. Never guess from a postcode or an address.
String _city(String code) => switch (code) {
  '3101' => 'Kepulauan Seribu',
  '3171' => 'Jakarta Selatan',
  '3172' => 'Jakarta Timur',
  '3173' => 'Jakarta Pusat',
  '3174' => 'Jakarta Barat',
  '3175' => 'Jakarta Utara',
  '3201' => 'Kab. Bogor',
  '3202' => 'Kab. Sukabumi',
  '3204' => 'Kab. Bandung',
  '3206' => 'Kab. Tasikmalaya',
  '3209' => 'Kab. Cirebon',
  '3216' => 'Kab. Bekasi',
  '3217' => 'Bandung Barat',
  '3271' => 'Bogor',
  '3272' => 'Sukabumi',
  '3273' => 'Bandung',
  '3274' => 'Cirebon',
  '3275' => 'Bekasi',
  '3276' => 'Depok',
  '3277' => 'Cimahi',
  '3278' => 'Tasikmalaya',
  '3322' => 'Kab. Semarang',
  '3372' => 'Surakarta',
  '3374' => 'Semarang',
  '3471' => 'Yogyakarta',
  '3507' => 'Kab. Malang',
  '3515' => 'Sidoarjo',
  '3573' => 'Malang',
  '3578' => 'Surabaya',
  '3603' => 'Kab. Tangerang',
  '3604' => 'Kab. Serang',
  '3671' => 'Tangerang',
  '3672' => 'Cilegon',
  '3673' => 'Serang',
  '3674' => 'Tangerang Selatan',
  _ => 'Wilayah $code',
};

String _carrier(String code) => switch (code) {
  'jnt' => 'J&T',
  'sicepat' => 'SiCepat',
  'anteraja' => 'Anteraja',
  'wahana' => 'Wahana',
  'ninja' => 'Ninja',
  'lion' => 'Lion',
  'ide' => 'IDexpress',
  _ => code.toUpperCase(),
};

class _CityRoutes extends StatelessWidget {
  const _CityRoutes(this.routes);
  final List<AdminCorridor>? routes;

  @override
  Widget build(BuildContext context) {
    final grouped = <(String, String), List<AdminCorridor>>{};
    for (final row in routes ?? const <AdminCorridor>[]) {
      (grouped[(row.origin, row.destination)] ??= []).add(row);
    }
    return _Panel(
      'Kurir per kota',
      Icons.local_shipping_outlined,
      'Hingga lima kombinasi rute dan kurir teratas. Panjang batang dibandingkan dengan jumlah tertinggi.',
      [
        if (grouped.isEmpty)
          const _Empty(
            'Belum cukup pesanan dengan kota dan kurir terverifikasi.',
          ),
        for (final group in grouped.entries)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${_city(group.key.$1)} → ${_city(group.key.$2)}',
                style: AdminTokens.cardTitleStyle,
              ),
              for (final row in group.value) ...[
                const SizedBox(height: 8),
                _Bar(
                  _carrier(row.courier),
                  row.count,
                  routes!.first.count,
                  AdminTokens.teal,
                  value: '${row.count} pesanan',
                ),
              ],
            ],
          ),
      ],
    );
  }
}

class _RepeatPurchases extends StatelessWidget {
  const _RepeatPurchases(this.counts, {required this.cohortRange});
  final List<int>? counts;
  final String? cohortRange;

  @override
  Widget build(BuildContext context) {
    final cohort = counts;
    return _Panel(
      'Pembelian ulang seller',
      Icons.autorenew_rounded,
      'Penjual yang membeli lagi di kategori stok yang sama dalam 30 hari sejak pembelian pertama.',
      [
        if (cohort == null)
          const _Empty(
            'Belum cukup penjual terverifikasi dengan riwayat 30 hari penuh.',
          )
        else ...[
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 18,
            runSpacing: 12,
            children: [
              ExcludeSemantics(
                child: SizedBox.square(
                  dimension: 94,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: CircularProgressIndicator(
                      value: cohort.last / cohort.first,
                      strokeWidth: 11,
                      strokeCap: StrokeCap.round,
                      backgroundColor: AdminTokens.neutralBg,
                      color: AdminTokens.teal,
                    ),
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _percent(cohort.last, cohort.first),
                    style: AdminTokens.pageTitleStyle.copyWith(
                      color: AdminTokens.tealDark,
                    ),
                  ),
                  Text(
                    '${cohort.last} dari ${cohort.first} penjual',
                    style: AdminTokens.cardTitleStyle,
                  ),
                ],
              ),
            ],
          ),
          _Fact('Membeli ulang', '${cohort.last}'),
          _Fact('Tidak membeli ulang', '${cohort.first - cohort.last}'),
          _Insight(
            Icons.date_range_rounded,
            cohortRange == null
                ? 'Semua penjual sudah melewati 30 hari pengamatan. Setiap penjual dihitung satu kali.'
                : 'Pembelian pertama pada $cohortRange. Masa pengamatan 30 hari sudah lengkap.',
          ),
        ],
      ],
    );
  }
}

class _Insight extends StatelessWidget {
  const _Insight(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AdminTokens.mintSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AdminTokens.tealDark),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: AdminTokens.sectionSubtitleStyle.copyWith(
              color: AdminTokens.tealDark,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Grid extends StatelessWidget {
  const _Grid({required this.children, this.maxColumns = 4});
  final List<Widget> children;
  final int maxColumns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final limit = (box.maxWidth / (maxColumns == 4 ? 245 : 380) / scale)
          .floor();
      final cols = limit >= 4 && children.length == 4 && maxColumns == 4
          ? 4
          : limit >= 2
          ? 2
          : 1;
      final width = (box.maxWidth - 14 * (cols - 1)) / cols;
      return Wrap(
        spacing: 14,
        runSpacing: 14,
        children: [
          for (final item in children) SizedBox(width: width, child: item),
        ],
      );
    },
  );
}

class _Metric extends StatefulWidget {
  const _Metric(this.label, this.value, this.hint, this.icon, this.color);
  final String label, value, hint;
  final IconData icon;
  final Color color;

  @override
  State<_Metric> createState() => _MetricState();
}

class _MetricState extends State<_Metric> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final color = widget.color;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: reduced ? Duration.zero : const Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
        transform: (!reduced && _hovered)
            ? Matrix4.translationValues(0, -2, 0)
            : Matrix4.identity(),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.white,
              Color.alphaBlend(
                color.withAlpha(_hovered ? 26 : 14),
                Colors.white,
              ),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(AdminTokens.cardRadius),
          border: Border.all(
            color: _hovered ? color.withAlpha(110) : AdminTokens.border,
          ),
          boxShadow: [
            BoxShadow(
              color: color.withAlpha(_hovered ? 26 : 10),
              blurRadius: _hovered ? 16 : 10,
              offset: Offset(0, _hovered ? 6 : 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AdminTokens.cardRadius),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 3.5,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color, color.withAlpha(110)],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: color.withAlpha(26),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: color.withAlpha(42)),
                          ),
                          alignment: Alignment.center,
                          child: Icon(widget.icon, color: color, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.label,
                            style: const TextStyle(
                              color: AdminTokens.inkSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      widget.value,
                      style: AdminTokens.pageTitleStyle.copyWith(
                        fontSize: 25,
                        letterSpacing: -0.6,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AdminTokens.surfaceMuted,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AdminTokens.border.withAlpha(180),
                        ),
                      ),
                      child: Text(
                        widget.hint,
                        style: AdminTokens.sectionSubtitleStyle.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel(this.title, this.icon, this.description, this.children);
  final String title, description;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AdminCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AdminTokens.mintSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AdminTokens.mintBorder),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: AdminTokens.tealDark, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: AdminTokens.sectionTitleStyle)),
          ],
        ),
        const SizedBox(height: 8),
        Text(description, style: AdminTokens.sectionSubtitleStyle),
        for (final child in children) ...[const SizedBox(height: 14), child],
      ],
    ),
  );
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: 12,
    runSpacing: 4,
    children: [
      Text(label, style: AdminTokens.pageSubtitleStyle),
      Text(value, style: AdminTokens.cardTitleStyle),
    ],
  );
}

class _Bar extends StatelessWidget {
  const _Bar(this.label, this.count, this.total, this.color, {this.value});
  final String? value;
  final String label;
  final int count, total;
  final Color color;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Fact(label, value ?? '$count'),
      const SizedBox(height: 6),
      ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: total == 0 ? 0 : count / total,
            color: color,
            backgroundColor: AdminTokens.neutralBg,
            minHeight: 10,
          ),
        ),
      ),
    ],
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;
  @override
  Widget build(BuildContext context) =>
      Text('—  $text', style: AdminTokens.sectionSubtitleStyle);
}

class _SegmentOption<T> {
  const _SegmentOption({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

class _SegmentedToggle<T> extends StatelessWidget {
  const _SegmentedToggle({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final List<_SegmentOption<T>> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AdminTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AdminTokens.border),
      ),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final item in items)
            Semantics(
              button: true,
              selected: item.value == value,
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(9),
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => onChanged(item.value),
                  child: AnimatedContainer(
                    duration: reduced
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: item.value == value
                          ? const LinearGradient(
                              colors: [AdminTokens.tealDark, AdminTokens.teal],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      color: item.value == value ? null : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: item.value == value
                          ? const [
                              BoxShadow(
                                color: Color(0x260F766E),
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ]
                          : const [],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (item.icon != null) ...[
                          Icon(
                            item.icon,
                            size: 15,
                            color: item.value == value
                                ? Colors.white
                                : AdminTokens.muted,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: item.value == value
                                  ? Colors.white
                                  : AdminTokens.inkSecondary,
                              fontSize: 12.5,
                              fontWeight: item.value == value
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AnalyticsToolbar extends StatelessWidget {
  const _AnalyticsToolbar({
    required this.days,
    required this.rangeLabel,
    required this.onDaysChanged,
  });

  final int days;
  final String rangeLabel;
  final ValueChanged<int>? onDaysChanged;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          _SegmentedToggle<int>(
            value: days,
            items: const [
              _SegmentOption(
                value: 7,
                label: '7 hari',
                icon: Icons.today_rounded,
              ),
              _SegmentOption(
                value: 30,
                label: '30 hari',
                icon: Icons.calendar_view_month_rounded,
              ),
              _SegmentOption(
                value: 90,
                label: '90 hari',
                icon: Icons.date_range_rounded,
              ),
            ],
            onChanged: (n) {
              if (days != n) onDaysChanged?.call(n);
            },
          ),
          Tooltip(
            message: 'Jendela tanggal laporan dihitung dalam zona waktu UTC',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: AdminTokens.mintSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AdminTokens.mintBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: AdminTokens.tealDark,
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      rangeLabel,
                      style: const TextStyle(
                        color: AdminTokens.tealDark,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
