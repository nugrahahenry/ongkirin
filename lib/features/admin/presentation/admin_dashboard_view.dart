import 'package:flutter/material.dart';

import 'admin_preview_shell.dart';
import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_tokens.dart';

/// Operational summary dashboard modeled on AD-03 v0.3 with friendly Ongkirin
/// brand hero using already-installed official assets.
///
/// Displays exactly four scoped metric slots (or `—` + honest reason when
/// unavailable). Never invents revenue, sparklines, or dummy counters.
class AdminDashboardView extends StatelessWidget {
  const AdminDashboardView({
    super.key,
    required this.activeProductsState,
    required this.lowStockState,
    required this.pendingPaymentState,
    required this.reviewFlagState,
    required this.onNavigate,
    required this.onRefreshPreview,
  });

  final AdminReadState<int> activeProductsState;
  final AdminReadState<int> lowStockState;
  final AdminReadState<int> pendingPaymentState;
  final AdminReadState<int> reviewFlagState;
  final ValueChanged<AdminPreviewPage> onNavigate;
  final VoidCallback onRefreshPreview;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminEntrance(child: _buildHeroBanner(context)),
        const SizedBox(height: 16),
        AdminEntrance(
          delayMs: 60,
          child: const AdminNoticeBanner(
            title: 'Akses admin belum aktif',
            message:
                'Ringkasan di bawah adalah struktur read-only. Tidak ada angka dummy, perubahan stok, atau akses pesanan pelanggan.',
            icon: Icons.verified_user_outlined,
          ),
        ),
        const SizedBox(height: 18),
        AdminEntrance(delayMs: 110, child: _buildMetricGrid()),
        const SizedBox(height: 20),
        AdminEntrance(delayMs: 170, child: _buildBottomPanels()),
      ],
    );
  }

  Widget _buildHeroBanner(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final showMascot = constraints.maxWidth >= 500 && scale < 1.6;
        final compact = constraints.maxWidth < 460;

        return ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0F766E),
                  Color(0xFF0D5C56),
                  Color(0xFF0F172A),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1F0F766E),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Stack(
              children: [
                // Subtle existing mint wave motif layer
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.14,
                    child: Image.asset(
                      'assets/brand/motifs/brand-bg-header-wave-mint.png',
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(compact ? 18 : 24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withAlpha(32),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withAlpha(55),
                                ),
                              ),
                              child: const Text(
                                'OPERASIONAL ONGKIRIN',
                                style: TextStyle(
                                  color: Color(0xFFD8F2E8),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Ringkasan operasional',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: compact ? 22 : 27,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Kemas. Kirim. Tenang. · Pantau katalog, stok, dan pesanan dalam satu ruang kerja ramah.',
                              style: TextStyle(
                                color: Color(0xFFE2F5EE),
                                fontSize: 13.5,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              children: [
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: AdminTokens.minTouch,
                                  ),
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: AdminTokens.tealDark,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          AdminTokens.controlRadius,
                                        ),
                                      ),
                                    ),
                                    onPressed: () =>
                                        onNavigate(AdminPreviewPage.products),
                                    icon: const Icon(
                                      Icons.inventory_2_outlined,
                                      size: 18,
                                    ),
                                    label: const Text('Buka katalog'),
                                  ),
                                ),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: AdminTokens.minTouch,
                                  ),
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: BorderSide(
                                        color: Colors.white.withAlpha(110),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          AdminTokens.controlRadius,
                                        ),
                                      ),
                                    ),
                                    onPressed: onRefreshPreview,
                                    icon: const Icon(
                                      Icons.refresh_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Muat ulang'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (showMascot) ...[
                        const SizedBox(width: 20),
                        _FloatingMascotBadge(
                          size: constraints.maxWidth >= 780 ? 148 : 112,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMetricGrid() {
    final cards = [
      AdminPreviewMetricCard(
        label: 'Produk aktif',
        state: activeProductsState,
        description: 'Jumlah produk dengan status aktif.',
        icon: Icons.inventory_2_outlined,
        iconTint: AdminTokens.mintSoft,
        iconColor: AdminTokens.teal,
      ),
      AdminPreviewMetricCard(
        label: 'Stok menipis',
        state: lowStockState,
        description: 'Batas stok perlu disepakati.',
        icon: Icons.warning_amber_rounded,
        iconTint: AdminTokens.warningBg,
        iconColor: AdminTokens.warningDot,
      ),
      AdminPreviewMetricCard(
        label: 'Menunggu pembayaran',
        state: pendingPaymentState,
        description: 'Status pesanan terverifikasi.',
        icon: Icons.schedule_rounded,
        iconTint: AdminTokens.warningBg,
        iconColor: AdminTokens.warningFg,
      ),
      AdminPreviewMetricCard(
        label: 'Perlu fulfillment review',
        state: reviewFlagState,
        description: 'Flag fulfillment_review.',
        icon: Icons.shield_outlined,
        iconTint: AdminTokens.dangerBg,
        iconColor: AdminTokens.dangerDot,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final cols = constraints.maxWidth >= 900 && scale < 1.5
            ? 4
            : constraints.maxWidth >= 460 && scale < 1.7
            ? 2
            : 1;
        const gap = 14.0;
        final itemWidth = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final card in cards) SizedBox(width: itemWidth, child: card),
          ],
        );
      },
    );
  }

  Widget _buildBottomPanels() {
    Widget buildReadiness({required bool compact}) => AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Kesiapan akses',
            style: TextStyle(
              color: AdminTokens.ink,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Hak akses dan data harus disetujui backend.',
            style: TextStyle(color: AdminTokens.muted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          _ReadinessRow(
            title: 'Identitas admin',
            subtitle: 'Verifikasi server dan role authoritative.',
            compact: compact,
          ),
          const Divider(height: 18, color: AdminTokens.border),
          _ReadinessRow(
            title: 'Katalog dan stok',
            subtitle: 'Write server-only; reservasi terlindungi.',
            compact: compact,
          ),
          const Divider(height: 18, color: AdminTokens.border),
          _ReadinessRow(
            title: 'Pesanan dan pembayaran',
            subtitle: 'Data pribadi owner-only saat ini.',
            compact: compact,
          ),
          const Divider(height: 18, color: AdminTokens.border),
          _ReadinessRow(
            title: 'Toko aktif',
            subtitle: 'Node demo perlu scope terverifikasi.',
            compact: compact,
          ),
        ],
      ),
    );

    final quickAccess = AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Akses cepat',
            style: TextStyle(
              color: AdminTokens.ink,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Area yang diusulkan untuk operasional.',
            style: TextStyle(color: AdminTokens.muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          _quickLink(
            icon: Icons.inventory_2_outlined,
            title: 'Kelola produk',
            subtitle: 'Katalog, harga, stok dan status.',
            onTap: () => onNavigate(AdminPreviewPage.products),
          ),
          const SizedBox(height: 10),
          _quickLink(
            icon: Icons.receipt_long_outlined,
            title: 'Tinjau pesanan',
            subtitle: 'Pembayaran, kurir dan fulfillment review.',
            onTap: () => onNavigate(AdminPreviewPage.orders),
          ),
          const SizedBox(height: 10),
          _quickLink(
            icon: Icons.storefront_outlined,
            title: 'Toko pengiriman',
            subtitle: 'Node demo dan asal pengiriman.',
            onTap: () => onNavigate(AdminPreviewPage.stores),
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final twoCol = constraints.maxWidth >= 820 && scale < 1.5;
        final compactRow = constraints.maxWidth < 360 || scale >= 1.5;
        if (twoCol) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 6, child: quickAccess),
                const SizedBox(width: 16),
                Expanded(flex: 5, child: buildReadiness(compact: false)),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            quickAccess,
            const SizedBox(height: 16),
            buildReadiness(compact: compactRow),
          ],
        );
      },
    );
  }

  Widget _quickLink({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AdminTokens.surfaceMuted,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AdminTokens.border),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AdminTokens.mintSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 19, color: AdminTokens.teal),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AdminTokens.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AdminTokens.muted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.arrow_forward_rounded,
                size: 18,
                color: AdminTokens.subtle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingMascotBadge extends StatefulWidget {
  const _FloatingMascotBadge({required this.size});

  final double size;

  @override
  State<_FloatingMascotBadge> createState() => _FloatingMascotBadgeState();
}

class _FloatingMascotBadgeState extends State<_FloatingMascotBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, child) {
        final dy = -4 * Curves.easeInOut.transform(_controller.value);
        return Transform.translate(offset: Offset(0, dy), child: child);
      },
      child: Container(
        width: widget.size,
        height: widget.size,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(24),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withAlpha(56)),
        ),
        child: Image.asset(
          'assets/hero/hero-home-signature-hug-foreground-512.webp',
          fit: BoxFit.contain,
          semanticLabel: 'Maskot Rin Ongkirin',
          errorBuilder: (_, _, _) => const Icon(
            Icons.local_shipping_outlined,
            size: 48,
            color: Color(0xFFD8F2E8),
          ),
        ),
      ),
    );
  }
}

class _ReadinessRow extends StatelessWidget {
  const _ReadinessRow({
    required this.title,
    required this.subtitle,
    required this.compact,
  });

  final String title;
  final String subtitle;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final info = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: Icon(
            Icons.lock_outline_rounded,
            size: 16,
            color: AdminTokens.teal,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AdminTokens.ink,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AdminTokens.muted,
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    const pill = AdminStatusPill(
      label: 'Pending',
      tone: AdminPillTone.warning,
      compact: true,
    );
    if (!compact) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: info),
          const SizedBox(width: 12),
          pill,
        ],
      );
    }
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 140),
          child: info,
        ),
        pill,
      ],
    );
  }
}
