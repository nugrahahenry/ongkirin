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
    this.onSignOut,
  });

  final AdminReadRepository? repository;
  final bool canReadDetail;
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

  static final _tabs = <(OrderStatusGroup?, String, IconData)>[
    (null, 'Semua', Icons.apps_rounded),
    (OrderStatusGroup.pending, 'Menunggu Pembayaran', Icons.schedule_rounded),
    (
      OrderStatusGroup.processing,
      FulfillmentRepository.featureEnabled ? 'Diproses & dikirim' : 'Diproses',
      Icons.local_shipping_outlined,
    ),
    (OrderStatusGroup.completed, 'Selesai', Icons.check_circle_outline_rounded),
    (
      OrderStatusGroup.cancelled,
      'Dibatalkan/Kedaluwarsa',
      Icons.cancel_outlined,
    ),
    (OrderStatusGroup.review, 'Perlu Review', Icons.report_problem_outlined),
  ];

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
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < _tabs.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        ChoiceChip(
                          avatar: Icon(
                            _tabs[i].$3,
                            size: 16,
                            color: _selectedTab == _tabs[i].$1
                                ? AdminTokens.tealDark
                                : AdminTokens.muted,
                          ),
                          label: Text(_tabs[i].$2),
                          selected: _selectedTab == _tabs[i].$1,
                          selectedColor: AdminTokens.mintSoft,
                          side: BorderSide(
                            color: _selectedTab == _tabs[i].$1
                                ? AdminTokens.mintBorder
                                : AdminTokens.border,
                          ),
                          labelStyle: TextStyle(
                            color: _selectedTab == _tabs[i].$1
                                ? AdminTokens.tealDark
                                : AdminTokens.inkSecondary,
                            fontSize: 12.5,
                            fontWeight: _selectedTab == _tabs[i].$1
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                          onSelected: (_) =>
                              setState(() => _selectedTab = _tabs[i].$1),
                        ),
                      ],
                    ],
                  ),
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
