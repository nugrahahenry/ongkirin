import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/formatting/formatters.dart';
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
        onAction: denied ? null : onRetryPreview,
      );
    }
    final settled = health == null ? 0 : health.paid + health.expired;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminPageHeading(
          eyebrow: 'Kinerja toko',
          title: 'Analitik',
          subtitle: _range(end, days),
          icon: Icons.insights_rounded,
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
            IconButton.filledTonal(
              tooltip: 'Muat ulang analitik',
              onPressed: onRetryPreview,
              icon: const Icon(Icons.refresh_rounded),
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
        if (sales != null) ...[
          const SizedBox(height: 16),
          _Grid(
            maxColumns: 2,
            children: [
              _Panel(
                'Perjalanan belanja',
                Icons.filter_alt_outlined,
                'Pesanan dibuat dalam periode ini dan dibayar sebelum akhir periode.',
                [
                  _Bar(
                    'Checkout',
                    sales.checkouts,
                    sales.checkouts,
                    AdminTokens.infoDot,
                  ),
                  _Bar(
                    'Lunas',
                    sales.converted,
                    sales.checkouts,
                    AdminTokens.teal,
                  ),
                  if (sales.funnel case final funnel?) ...[
                    const Divider(),
                    const Text(
                      'Kunjungan berurutan',
                      style: AdminTokens.cardTitleStyle,
                    ),
                    for (final (i, label) in const [
                      'Katalog',
                      'Detail produk',
                      'Keranjang',
                      'Pembelian',
                    ].indexed)
                      _Bar(label, funnel[i], funnel.first, AdminTokens.teal),
                  ] else
                    const _Empty('Riwayat kunjungan katalog belum tersedia.'),
                ],
              ),
              _Panel(
                'Koleksi pilihan',
                Icons.collections_bookmark_outlined,
                'Jumlah kunjungan unik yang membuka tiap koleksi.',
                [
                  if (sales.collections case final clicks?)
                    for (final (i, label) in const [
                      'Seller Essentials',
                      'Koleksi Hadiah',
                      'Bundling Pilihan',
                      'Saatnya Restock',
                    ].indexed)
                      _Bar(
                        label,
                        clicks[i],
                        clicks.reduce((a, b) => a > b ? a : b),
                        AdminTokens.teal,
                      )
                  else
                    const _Empty(
                      'Belum ada ringkasan klik yang dapat ditampilkan.',
                    ),
                ],
              ),
              _Panel(
                'Rute dan kurir',
                Icons.local_shipping_outlined,
                'Hingga lima rute teratas berdasarkan kode kota dan pesanan lunas.',
                [
                  if (sales.corridors case final routes?)
                    for (final route in routes)
                      _Fact(
                        '${route.origin} → ${route.destination} · ${route.courier.toUpperCase()}',
                        '${route.count}',
                      )
                  else
                    const _Empty('Belum ada rute dengan cakupan yang cukup.'),
                ],
              ),
              _Panel(
                'Pembelian ulang',
                Icons.autorenew_rounded,
                'Penjual yang kembali membeli kategori yang sama dalam 30 hari.',
                [
                  if (sales.retention case final counts?)
                    _Fact(
                      '${counts.last} dari ${counts.first} penjual',
                      _percent(counts.last, counts.first),
                    )
                  else
                    const _Empty('Riwayat pembelian ulang belum mencukupi.'),
                ],
              ),
            ],
          ),
        ],
      ],
    );
  }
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
  const _Bar(this.label, this.count, this.total, this.color);
  final String label;
  final int count, total;
  final Color color;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Fact(label, '$count'),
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
