import 'package:flutter/material.dart';

import '../../../core/widgets/studio_hero_banner.dart';
import '../../../data/models/order_detail.dart';
import '../../../data/repositories/admin_read_repository.dart';
import '../../../data/repositories/fulfillment_repository.dart';
import 'admin_local_orders.dart';
import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_tokens.dart';

/// Orders Management page modeled on AD-03 v0.3 (`orders-1440.png`).
///
/// Uses `AdminReadPhase.unavailable` by default — zero fake customer orders or
/// amounts. Includes an explicit classifier scenario reviewer powered by the
/// shared [classifyOrderStatus] helper.
class AdminOrderList extends StatefulWidget {
  const AdminOrderList({
    super.key,
    required this.phase,
    this.onRetryPreview,
    this.repository,
    this.canReadDetail = false,
    this.pendingMetric,
    this.reviewMetric,
    this.onSignOut,
  });

  final AdminReadRepository? repository;
  final bool canReadDetail;
  final int? pendingMetric;
  final int? reviewMetric;
  final VoidCallback? onSignOut;
  final AdminReadPhase phase;
  final VoidCallback? onRetryPreview;

  @override
  State<AdminOrderList> createState() => _AdminOrderListState();
}

class _AdminOrderListState extends State<AdminOrderList> {
  int _refresh = 0;
  bool get local => widget.repository != null;
  OrderStatusGroup? _selectedTab; // null = Semua
  Map<OrderStatusGroup?, int>? _fullCounts;

  static final _tabs = <(OrderStatusGroup?, String, IconData, Color)>[
    (null, 'Semua', Icons.apps_rounded, AdminTokens.teal),
    (
      OrderStatusGroup.pending,
      'Menunggu Pembayaran',
      Icons.schedule_rounded,
      AdminTokens.warningDot,
    ),
    (
      OrderStatusGroup.processing,
      FulfillmentRepository.featureEnabled ? 'Diproses & dikirim' : 'Diproses',
      Icons.local_shipping_outlined,
      AdminTokens.infoDot,
    ),
    (
      OrderStatusGroup.completed,
      'Selesai',
      Icons.check_circle_outline_rounded,
      AdminTokens.successDot,
    ),
    (
      OrderStatusGroup.cancelled,
      'Dibatalkan/Kedaluwarsa',
      Icons.cancel_outlined,
      AdminTokens.neutralDot,
    ),
    (
      OrderStatusGroup.review,
      'Perlu Review',
      Icons.report_problem_outlined,
      AdminTokens.dangerDot,
    ),
  ];

  int? _countFor(OrderStatusGroup? group) {
    final full = _fullCounts;
    if (full != null) return full[group] ?? 0;
    return switch (group) {
      OrderStatusGroup.pending => widget.pendingMetric,
      OrderStatusGroup.review => widget.reviewMetric,
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final phase = widget.phase;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeading(),
        const SizedBox(height: 16),
        AdminNoticeBanner(
          title: 'Privasi transaksi',
          message: local
              ? 'Identitas penerima disembunyikan. Status pembayaran mengikuti catatan transaksi.'
              : 'Akses lintas pemilik belum diizinkan oleh kontrak existing. Status pembayaran harus diverifikasi server / Midtrans Sandbox.',
          icon: Icons.verified_user_outlined,
        ),
        const SizedBox(height: 16),
        if (phase == AdminReadPhase.denied)
          const AdminStatePanel(
            phase: AdminReadPhase.denied,
            badgeLabel: 'Akses dibatasi',
            title: 'Akses tidak diizinkan',
            message: 'Akun ini belum memiliki izin untuk melihat data pesanan.',
          )
        else ...[
          _buildOrdersCard(phase),
        ],
      ],
    );
  }

  Widget _buildHeading() {
    return StudioHeroBanner(
      key: const ValueKey('admin-orders-studio-hero'),
      eyebrow: 'Pemrosesan Pesanan',
      eyebrowIcon: Icons.receipt_long_outlined,
      title: 'Pesanan',
      subtitle:
          'Pantau pembayaran, status kirim, dan verifikasi setiap transaksi.',
      smallBackgroundAsset:
          'assets/hero_studio_preview/bg-admin-orders-landscape-768.webp',
      largeBackgroundAsset:
          'assets/hero_studio_preview/bg-admin-orders-landscape-1536.webp',
      contentMinHeightCompact: 148,
      contentMinHeightTablet: 174,
      contentMinHeightDesktop: 192,
      copyWidthFraction: 0.60,
      metaChips: [
        const StudioHeroMetaChip(
          icon: Icons.privacy_tip_outlined,
          label: 'Privasi penerima terjaga',
        ),
        if (local)
          StudioHeroMetaChip(
            icon: Icons.refresh_rounded,
            label: 'Muat ulang',
            emphasized: true,
            onTap: () => setState(() => _refresh++),
          )
        else
          StudioHeroMetaChip(
            icon: Icons.refresh_rounded,
            label: 'Muat ulang',
            onTap: widget.onRetryPreview,
          ),
      ],
    );
  }

  Widget _buildOrdersCard(AdminReadPhase phase) {
    return AdminCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: AdminSectionHeader(
                        icon: Icons.filter_list_rounded,
                        title: 'Daftar pesanan',
                        subtitle:
                            'Filter berdasarkan tahap pembayaran dan pemenuhan pesanan.',
                      ),
                    ),
                    if (_selectedTab != null)
                      TextButton.icon(
                        onPressed: () => setState(() => _selectedTab = null),
                        icon: const Icon(Icons.close_rounded, size: 16),
                        label: const Text('Reset'),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final scale =
                        MediaQuery.textScalerOf(context).scale(14) / 14;
                    final w = constraints.maxWidth;
                    final cols = w >= 920 && scale < 1.35
                        ? 6
                        : (w >= 620 && scale < 1.5 ? 3 : (w >= 300 ? 2 : 1));
                    const gap = 10.0;
                    final cardWidth = (w - gap * (cols - 1)) / cols;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final tab in _tabs)
                          SizedBox(
                            width: cardWidth,
                            child: _OrderFilterCard(
                              label: tab.$2,
                              icon: tab.$3,
                              accent: tab.$4,
                              count: _countFor(tab.$1),
                              selected: _selectedTab == tab.$1,
                              onTap: () => setState(() {
                                _selectedTab = tab.$1;
                              }),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          if (local)
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              child: AdminLocalOrders(
                key: ValueKey((_selectedTab, _refresh)),
                repository: widget.repository!,
                group: _selectedTab,
                canReadDetail: widget.canReadDetail,
                onSignOut: widget.onSignOut,
                onFullCounts: (counts) => setState(() => _fullCounts = counts),
              ),
            )
          else ...[
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 720) return const SizedBox.shrink();
                const hs = TextStyle(
                  color: AdminTokens.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                );
                return Container(
                  color: AdminTokens.surfaceMuted,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  child: const Row(
                    children: [
                      Expanded(flex: 2, child: Text('Invoice', style: hs)),
                      Expanded(flex: 2, child: Text('Dibuat', style: hs)),
                      Expanded(
                        flex: 2,
                        child: Text('Status pesanan', style: hs),
                      ),
                      Expanded(flex: 2, child: Text('Pembayaran', style: hs)),
                      Expanded(flex: 1, child: Text('Total', style: hs)),
                      Expanded(flex: 1, child: Text('Kurir', style: hs)),
                      Expanded(flex: 1, child: Text('Review', style: hs)),
                    ],
                  ),
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: switch (phase) {
                AdminReadPhase.loading => const AdminStatePanel(
                  phase: AdminReadPhase.loading,
                  title: 'Memuat pesanan',
                  message: '',
                ),
                AdminReadPhase.error => AdminStatePanel(
                  phase: AdminReadPhase.error,
                  badgeLabel: 'Gangguan layanan',
                  title: 'Daftar pesanan belum dapat dimuat',
                  message:
                      'Tidak dapat menghubungi layanan pesanan admin. Coba muat ulang.',
                  actionLabel: 'Coba lagi',
                  onAction: widget.onRetryPreview,
                ),
                AdminReadPhase.empty => const AdminStatePanel(
                  phase: AdminReadPhase.empty,
                  title: 'Belum ada pesanan pada tab ini',
                  message:
                      'Dataset terotorisasi kosong untuk filter status yang dipilih.',
                ),
                _ => AdminStatePanel(
                  phase: AdminReadPhase.empty,
                  icon: Icons.receipt_long_outlined,
                  title: 'Belum ada pesanan tersinkron',
                  message:
                      'Pesanan pelanggan akan muncul otomatis di sini saat sesi admin terhubung ke server.',
                  actionLabel: widget.onRetryPreview == null
                      ? null
                      : 'Muat ulang',
                  onAction: widget.onRetryPreview,
                ),
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _OrderFilterCard extends StatefulWidget {
  const _OrderFilterCard({
    required this.label,
    required this.icon,
    required this.accent,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color accent;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_OrderFilterCard> createState() => _OrderFilterCardState();
}

class _OrderFilterCardState extends State<_OrderFilterCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final selected = widget.selected;
    final accent = widget.accent;
    return Semantics(
      button: true,
      selected: selected,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: reduced ? Duration.zero : const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          transform: (!reduced && _hovered && !selected)
              ? Matrix4.translationValues(0, -1.5, 0)
              : Matrix4.identity(),
          decoration: BoxDecoration(
            gradient: selected
                ? LinearGradient(
                    colors: [
                      Color.alphaBlend(accent.withAlpha(32), Colors.white),
                      Colors.white,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: selected
                ? null
                : (_hovered ? AdminTokens.surfaceMuted : Colors.white),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? accent
                  : (_hovered ? accent.withAlpha(110) : AdminTokens.border),
              width: selected ? 1.5 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: accent.withAlpha(30),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : const [],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: selected ? accent : accent.withAlpha(24),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            widget.icon,
                            size: 16,
                            color: selected ? Colors.white : accent,
                          ),
                        ),
                        if (selected)
                          Icon(
                            Icons.check_circle_rounded,
                            size: 17,
                            color: accent,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      widget.count == null ? '—' : '${widget.count}',
                      style: TextStyle(
                        color: selected ? AdminTokens.ink : AdminTokens.ink,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        height: 1.05,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected
                            ? AdminTokens.ink
                            : AdminTokens.inkSecondary,
                        fontSize: 11.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
