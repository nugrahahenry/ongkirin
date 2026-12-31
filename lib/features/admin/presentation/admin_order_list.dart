import 'package:flutter/material.dart';

import '../../../data/models/order_detail.dart';
import '../../../data/repositories/admin_read_repository.dart';
import '../../../data/repositories/fulfillment_repository.dart';
import 'admin_local_orders.dart';
import 'admin_order_detail_drawer.dart';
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
  final FocusNode _drawerTriggerFocus = FocusNode();
  OrderStatusGroup? _selectedTab; // null = Semua
  AdminOrderScenario _selectedScenario = kAdminOrderScenarios.first;

  @override
  void dispose() {
    _drawerTriggerFocus.dispose();
    super.dispose();
  }

  static const _tabs = <(OrderStatusGroup?, String, IconData)>[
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
            badgeLabel: '403 · preview',
            title: 'Contoh akses ditolak',
            message:
                'Akses ditolak oleh kontrak server. Tidak ada data pesanan pelanggan yang dibuka.',
          )
        else ...[
          _buildOrdersCard(phase),
          if (!local) ...[
            const SizedBox(height: 16),
            _buildLegendCard(),
            const SizedBox(height: 16),
            _buildScenarioReviewer(),
          ],
        ],
      ],
    );
  }

  Widget _buildHeading() {
    return AdminPageHeading(
      eyebrow: 'Operasional Ongkirin',
      title: 'Pesanan',
      subtitle:
          'Pantau alur pesanan, status pembayaran, dan tinjauan pengiriman dengan aman.',
      icon: Icons.receipt_long_rounded,
      gradient: const LinearGradient(
        colors: [Color(0xFFD3ECE8), Color(0xFFECF8F6), Color(0xFFFFF1D6)],
        stops: [0.0, 0.58, 1.0],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderColor: const Color(0xFFBCE0DA),
      trailing: local
          ? OutlinedButton.icon(
              onPressed: () => setState(() => _refresh++),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Muat ulang'),
            )
          : ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AdminTokens.minTouch,
              ),
              child: OutlinedButton.icon(
                focusNode: _drawerTriggerFocus,
                style: OutlinedButton.styleFrom(
                  backgroundColor: AdminTokens.surface,
                  foregroundColor: AdminTokens.ink,
                  side: const BorderSide(color: AdminTokens.borderStrong),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      AdminTokens.controlRadius,
                    ),
                  ),
                ),
                onPressed: widget.phase == AdminReadPhase.denied
                    ? null
                    : () => showAdminOrderDetailDrawer(
                        context: context,
                        scenario: _selectedScenario,
                        returnFocusNode: _drawerTriggerFocus,
                      ),
                icon: const Icon(Icons.receipt_long_outlined, size: 18),
                label: const Text('Preview drawer detail'),
              ),
            ),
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
                const AdminSectionHeader(
                  icon: Icons.filter_list_rounded,
                  title: 'Daftar pesanan',
                  subtitle:
                      'Filter berdasarkan tahap pembayaran dan pemenuhan pesanan.',
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tab in _tabs)
                      ChoiceChip(
                        avatar: Icon(
                          tab.$3,
                          size: 16,
                          color: _selectedTab == tab.$1
                              ? AdminTokens.tealDark
                              : AdminTokens.muted,
                        ),
                        label: Text(tab.$2),
                        selected: _selectedTab == tab.$1,
                        selectedColor: AdminTokens.mintSoft,
                        side: BorderSide(
                          color: _selectedTab == tab.$1
                              ? AdminTokens.mintBorder
                              : AdminTokens.border,
                        ),
                        labelStyle: TextStyle(
                          color: _selectedTab == tab.$1
                              ? AdminTokens.tealDark
                              : AdminTokens.inkSecondary,
                          fontSize: 12.5,
                          fontWeight: _selectedTab == tab.$1
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                        onSelected: (_) =>
                            setState(() => _selectedTab = tab.$1),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (local)
            AdminLocalOrders(
              key: ValueKey((_selectedTab, _refresh)),
              repository: widget.repository!,
              group: _selectedTab,
              canReadDetail: widget.canReadDetail,
              onSignOut: widget.onSignOut,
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
                  badgeLabel: '503 · preview',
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
                _ => const AdminStatePanel(
                  phase: AdminReadPhase.unavailable,
                  icon: Icons.receipt_long_outlined,
                  badgeLabel: 'Menunggu sinkronisasi',
                  title: 'Data belum tersedia',
                  message:
                      'Daftar transaksi pelanggan akan tampil di sini setelah akses pesanan server aktif dan terverifikasi.',
                ),
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLegendCard() {
    return AdminCard(
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminSectionHeader(
            icon: Icons.palette_outlined,
            title: 'Legenda status',
            subtitle: 'Arti warna dan label pada daftar pesanan.',
            tint: Color(0xFFE8F4FC),
            iconColor: Color(0xFF0369A1),
          ),
          SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AdminStatusPill(
                label: 'Menunggu pembayaran',
                tone: AdminPillTone.warning,
                compact: true,
              ),
              AdminStatusPill(
                label: 'Diproses',
                tone: AdminPillTone.info,
                compact: true,
              ),
              AdminStatusPill(
                label: 'Selesai',
                tone: AdminPillTone.success,
                compact: true,
              ),
              AdminStatusPill(
                label: 'Dibatalkan / kedaluwarsa',
                tone: AdminPillTone.neutral,
                compact: true,
              ),
              AdminStatusPill(
                label: 'Perlu review',
                tone: AdminPillTone.danger,
                compact: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildScenarioReviewer() {
    final s = _selectedScenario;
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AdminSectionHeader(
            icon: Icons.rule_rounded,
            title: 'Simulasi aturan status pesanan',
            subtitle:
                'Uji kombinasi status pembayaran dan pengiriman menggunakan aturan klasifikasi resmi.',
            tint: Color(0xFFF3EEFE),
            iconColor: Color(0xFF6D28D9),
          ),
          const SizedBox(height: 14),
          const Text(
            'Contoh kombinasi status',
            style: TextStyle(
              color: AdminTokens.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            key: const ValueKey('admin-order-scenario-dropdown'),
            initialValue: s.id,
            isExpanded: true,
            items: [
              for (final item in kAdminOrderScenarios)
                DropdownMenuItem(
                  value: item.id,
                  child: Text(item.title, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (id) {
              final next = kAdminOrderScenarios
                  .where((item) => item.id == id)
                  .firstOrNull;
              if (next != null) setState(() => _selectedScenario = next);
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AdminStatusPill(
                label: s.displayLabel,
                tone: adminOrderTone(s.statusGroup),
                compact: true,
              ),
              Text(
                'order: ${s.orderStatus} · payment: ${s.paymentStatus}',
                style: const TextStyle(
                  color: AdminTokens.inkSecondary,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'fulfillment_review: ${s.fulfillmentReview} · verified (input skenario): ${s.verified} · canResumePayment: ${s.canResumePayment} · cancellationConfirmed: ${s.cancellationConfirmed}\nResumability/verification memerlukan kontrak server; bukan field baru OrderSummary.',
            style: const TextStyle(
              color: AdminTokens.muted,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AdminTokens.minTouch),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AdminTokens.ink,
                side: const BorderSide(color: AdminTokens.borderStrong),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    AdminTokens.controlRadius,
                  ),
                ),
              ),
              onPressed: () =>
                  showAdminOrderDetailDrawer(context: context, scenario: s),
              child: const Text('Preview detail skenario'),
            ),
          ),
        ],
      ),
    );
  }
}
