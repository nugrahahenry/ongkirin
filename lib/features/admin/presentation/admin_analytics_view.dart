import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/formatting/formatters.dart';
import '../../../core/widgets/ongkirin_refresh.dart';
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
          eyebrow: 'Kinerja Toko · $days Hari',
          eyebrowIcon: Icons.insights_rounded,
          title: 'Analitik',
          subtitle:
              'Ringkasan penjualan, konversi checkout, dan kesehatan layanan toko.',
          smallBackgroundAsset:
              'assets/hero_studio_preview/bg-admin-analytics-landscape-768.webp',
          largeBackgroundAsset:
              'assets/hero_studio_preview/bg-admin-analytics-landscape-1536.webp',
          backgroundAlignment: const Alignment(0.85, 0.0),
          typography: StudioHeroTypography.frostedPlate,
          contentMinHeightCompact: 148,
          contentMinHeightTablet: 176,
          contentMinHeightDesktop: 196,
          copyWidthFraction: 0.56,
          hugCopyWidth: true,
          metaChips: [
            StudioHeroMetaChip(
              icon: Icons.calendar_today_outlined,
              label: _range(end, days),
            ),
            if (sales != null)
              StudioHeroMetaChip(
                icon: Icons.receipt_long_outlined,
                label: '${sales.paidOrders} lunas',
                emphasized: true,
              ),
            if (health != null)
              StudioHeroMetaChip(
                icon: Icons.speed_rounded,
                label: '${health.requests} sampel layanan',
              ),
            if (onRetryPreview != null)
              StudioHeroMetaChip(
                icon: Icons.refresh_rounded,
                label: 'Muat ulang',
                onTap: onRetryPreview,
              ),
          ],
          bottomSlot: (sales != null || health != null)
              ? Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (sales != null)
                      _HeroStatBadge(
                        label: 'Checkout tercatat',
                        value: '${sales.checkouts} sesi',
                        icon: Icons.shopping_cart_checkout_rounded,
                      ),
                    if (health != null)
                      _HeroStatBadge(
                        label: 'Status antrean',
                        value: health.review > 0
                            ? '${health.review} perlu tinjau'
                            : 'Semua terkendali',
                        icon: health.review > 0
                            ? Icons.flag_outlined
                            : Icons.verified_outlined,
                        warning: health.review > 0,
                      ),
                  ],
                )
              : null,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final n in const [7, 30, 90])
                    ChoiceChip(
                      label: Text('$n hari'),
                      selected: days == n,
                      onSelected: (_) {
                        if (days != n) onDaysChanged?.call(n);
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            AnimatedRefreshIconButton(
              tooltip: 'Muat ulang analitik',
              filledTonal: true,
              onPressed: onRetryPreview,
            ),
          ],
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
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              const Text(
                'Aktivitas belanja',
                style: AdminTokens.sectionTitleStyle,
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final option in [false, true])
                    ChoiceChip(
                      label: Text(option ? 'Skenario' : 'Data toko'),
                      selected: scenario == option,
                      onSelected: (_) => setState(() => _useScenario = option),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            scenario
                ? 'Contoh dengan ${example.funnel.first} kunjungan sintetis. Angka contoh terpisah dari penjualan dan filter tanggal.'
                : 'Setiap kunjungan dihitung sekali per sesi per hari. Kelompok kecil disembunyikan untuk menjaga privasi.',
            style: AdminTokens.sectionSubtitleStyle,
          ),
          const SizedBox(height: 12),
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

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.hint, this.icon, this.color);
  final String label, value, hint;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => AdminCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: AdminTokens.cardTitleStyle)),
          ],
        ),
        const SizedBox(height: 12),
        Text(value, style: AdminTokens.pageTitleStyle),
        const SizedBox(height: 6),
        Text(hint, style: AdminTokens.sectionSubtitleStyle),
      ],
    ),
  );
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
            Icon(icon, color: AdminTokens.teal, size: 21),
            const SizedBox(width: 9),
            Expanded(child: Text(title, style: AdminTokens.sectionTitleStyle)),
          ],
        ),
        const SizedBox(height: 6),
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
        child: LinearProgressIndicator(
          value: total == 0 ? 0 : count / total,
          color: color,
          backgroundColor: AdminTokens.neutralBg,
          borderRadius: BorderRadius.circular(4),
          minHeight: 8,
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

class _HeroStatBadge extends StatelessWidget {
  const _HeroStatBadge({
    required this.label,
    required this.value,
    required this.icon,
    this.warning = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final accent = warning ? AdminTokens.warningFg : AdminTokens.tealDark;
    final tint = warning ? AdminTokens.warningBg : AdminTokens.mintSoft;
    final border = warning ? const Color(0xFFFCD34D) : AdminTokens.mintBorder;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(232),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 15, color: accent),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AdminTokens.muted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: warning ? AdminTokens.warningFg : AdminTokens.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
