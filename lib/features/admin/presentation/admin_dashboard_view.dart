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
    this.localReview = false,
    this.canManage = false,
    this.lowStockThreshold,
    this.onSellerReview,
    this.sellerCount,
    this.onShop,
  });

  final AdminReadState<int> activeProductsState;
  final AdminReadState<int> lowStockState;
  final AdminReadState<int> pendingPaymentState;
  final AdminReadState<int> reviewFlagState;
  final ValueChanged<AdminPreviewPage> onNavigate;
  final VoidCallback onRefreshPreview;
  final bool localReview;
  final bool canManage;
  final int? lowStockThreshold;
  final VoidCallback? onSellerReview;
  final VoidCallback? onShop;
  final String? sellerCount;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (localReview)
          AdminEntrance(child: _shopHeader())
        else ...[
          AdminEntrance(child: _buildHeroBanner(context)),
          const SizedBox(height: 16),
          const AdminEntrance(
            delayMs: 60,
            child: AdminNoticeBanner(
              title: 'Status sinkronisasi data',
              message:
                  'Seluruh ringkasan di bawah siap menampilkan angka langsung begitu layanan backend terhubung. Saat ini tidak ada angka simulasi yang ditampilkan.',
              icon: Icons.cloud_sync_outlined,
            ),
          ),
        ],
        const SizedBox(height: 18),
        AdminEntrance(delayMs: 110, child: _buildMetricGrid()),
        const SizedBox(height: 20),
        AdminEntrance(delayMs: 170, child: _buildBottomPanels()),
      ],
    );
  }

  Widget _shopHeader() => LayoutBuilder(
    builder: (context, box) {
      final roomy =
          box.maxWidth >= 650 &&
          MediaQuery.textScalerOf(context).scale(14) <= 20;
      return Container(
        padding: EdgeInsets.all(roomy ? 20 : 14),
        decoration: BoxDecoration(
          color: AdminTokens.mintSoft,
          border: Border.all(color: AdminTokens.mintBorder),
          borderRadius: BorderRadius.circular(20),
          image: const DecorationImage(
            image: AssetImage(
              'assets/brand/motifs/brand-bg-header-wave-mint.png',
            ),
            fit: BoxFit.cover,
            opacity: .34,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: const Text(
                      'Ringkasan operasional',
                      style: TextStyle(
                        fontSize: 23,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: AdminTokens.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.shield_outlined,
                        size: 16,
                        color: AdminTokens.tealDark,
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Katalog',
                        style: TextStyle(
                          color: AdminTokens.muted,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          canManage ? 'Akses kelola' : 'Akses baca saja',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AdminTokens.tealDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (roomy || onShop == null)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AdminTokens.teal,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(44, 48),
                          ),
                          onPressed: () =>
                              onNavigate(AdminPreviewPage.products),
                          icon: const Icon(
                            Icons.inventory_2_outlined,
                            size: 19,
                          ),
                          label: const Text('Buka katalog'),
                        ),
                      if (onShop != null)
                        OutlinedButton.icon(
                          onPressed: onShop,
                          icon: const Icon(Icons.open_in_new_rounded, size: 18),
                          label: const Text('Lihat toko'),
                        ),
                      TextButton.icon(
                        onPressed: onRefreshPreview,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Muat ulang'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (roomy) const _FloatingMascotBadge(size: 104),
          ],
        ),
      );
    },
  );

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
        description: 'Tayang di katalog.',
        icon: Icons.inventory_2_outlined,
        iconTint: AdminTokens.mintSoft,
        iconColor: AdminTokens.teal,
      ),
      AdminPreviewMetricCard(
        label: 'Stok menipis',
        state: lowStockState,
        description: lowStockThreshold == null
            ? 'Batas stok perlu disepakati.'
            : 'Stok tersedia ≤ $lowStockThreshold unit.',
        icon: Icons.warning_amber_rounded,
        iconTint: AdminTokens.warningBg,
        iconColor: AdminTokens.warningDot,
      ),
      AdminPreviewMetricCard(
        label: 'Menunggu pembayaran',
        state: pendingPaymentState,
        description: 'Pesanan belum dibayar.',
        icon: Icons.schedule_rounded,
        iconTint: AdminTokens.warningBg,
        iconColor: AdminTokens.warningFg,
      ),
      AdminPreviewMetricCard(
        label: localReview ? 'Tinjauan pengiriman' : 'Perlu fulfillment review',
        state: reviewFlagState,
        description: localReview
            ? 'Pesanan perlu diperiksa.'
            : 'Flag fulfillment_review.',
        icon: Icons.shield_outlined,
        iconTint: AdminTokens.dangerBg,
        iconColor: AdminTokens.dangerDot,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final readableWidth = constraints.maxWidth / scale;
        final cols = readableWidth >= 880
            ? 4
            : readableWidth >= 328
            ? 2
            : 1;
        final gap = constraints.maxWidth < 480 ? 10.0 : 14.0;
        return Column(
          children: [
            for (var row = 0; row < cards.length; row += cols) ...[
              if (row > 0) SizedBox(height: gap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var col = 0; col < cols; col++) ...[
                      if (col > 0) SizedBox(width: gap),
                      Expanded(child: cards[row + col]),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _priorities() {
    Widget task(
      IconData icon,
      String label,
      String? count,
      VoidCallback action,
    ) {
      final active = count != null && count != '0';
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: action,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            child: Row(
              children: [
                Icon(icon, size: 21, color: AdminTokens.tealDark),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AdminTokens.ink,
                        ),
                      ),
                      Text(
                        count == null
                            ? 'Jumlah belum tersedia'
                            : active
                            ? '$count menunggu tindak lanjut'
                            : 'Tidak ada antrean',
                        style: TextStyle(
                          color: active
                              ? AdminTokens.warningFg
                              : AdminTokens.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AdminTokens.muted,
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Positive queues first, then unknown counts, then confirmed empty queues.
    // Keep the same order within each group, including capped seller counts.
    final tasks = [
      if (onSellerReview != null)
        (
          Icons.storefront_outlined,
          'Verifikasi seller',
          sellerCount,
          onSellerReview!,
        ),
      (
        Icons.local_shipping_outlined,
        'Periksa pengiriman',
        reviewFlagState.value?.toString(),
        () => onNavigate(AdminPreviewPage.orders),
      ),
      (
        Icons.inventory_2_outlined,
        'Periksa stok',
        lowStockState.value?.toString(),
        () => onNavigate(AdminPreviewPage.products),
      ),
      (
        Icons.schedule_outlined,
        'Pantau pembayaran',
        pendingPaymentState.value?.toString(),
        () => onNavigate(AdminPreviewPage.orders),
      ),
    ];
    final ordered = [
      ...tasks.where((item) => item.$3 != null && item.$3 != '0'),
      ...tasks.where((item) => item.$3 == null),
      ...tasks.where((item) => item.$3 == '0'),
    ];
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdminSectionHeader(
            icon: Icons.checklist_rounded,
            title: 'Antrean kerja',
            subtitle: 'Tugas yang menunggu ditampilkan lebih dulu.',
          ),
          const SizedBox(height: 8),
          for (final item in ordered) ...[
            if (item != ordered.first)
              const Divider(height: 1, color: AdminTokens.border),
            task(item.$1, item.$2, item.$3, item.$4),
          ],
        ],
      ),
    );
  }

  Widget _buildBottomPanels() {
    Widget buildReadiness({required bool compact}) => localReview
        ? _priorities()
        : AdminCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AdminSectionHeader(
                  icon: Icons.checklist_rounded,
                  title: 'Kesiapan akses',
                  subtitle: 'Tahapan otorisasi layanan sebelum data aktif.',
                  tint: const Color(0xFFFFF4DE),
                  iconColor: const Color(0xFFB45309),
                ),
                const SizedBox(height: 14),
                _ReadinessRow(
                  icon: Icons.admin_panel_settings_outlined,
                  title: 'Identitas operator',
                  subtitle: 'Verifikasi sesi dan peran resmi dari server.',
                  compact: compact,
                ),
                const Divider(height: 18, color: AdminTokens.border),
                _ReadinessRow(
                  icon: Icons.inventory_2_outlined,
                  title: 'Katalog dan stok',
                  subtitle: 'Perubahan stok terkunci agar reservasi aman.',
                  compact: compact,
                ),
                const Divider(height: 18, color: AdminTokens.border),
                _ReadinessRow(
                  icon: Icons.receipt_long_outlined,
                  title: 'Pesanan dan pembayaran',
                  subtitle: 'Privasi penerima terlindungi secara default.',
                  compact: compact,
                ),
                const Divider(height: 18, color: AdminTokens.border),
                _ReadinessRow(
                  icon: Icons.storefront_outlined,
                  title: 'Toko pengiriman',
                  subtitle:
                      'Lokasi asal yang digunakan untuk perhitungan ongkir.',
                  compact: compact,
                ),
              ],
            ),
          );

    final quickAccess = AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdminSectionHeader(
            icon: Icons.bolt_rounded,
            title: 'Akses cepat',
            subtitle: 'Navigasi langsung ke area operasional harian.',
          ),
          const SizedBox(height: 14),
          _quickLink(
            icon: Icons.inventory_2_rounded,
            tint: const Color(0xFFE7F6F0),
            iconColor: AdminTokens.tealDark,
            title: localReview && !canManage ? 'Lihat produk' : 'Kelola produk',
            subtitle: 'Katalog, harga, berat, stok dan status tayang.',
            onTap: () => onNavigate(AdminPreviewPage.products),
          ),
          const SizedBox(height: 10),
          _quickLink(
            icon: Icons.receipt_long_rounded,
            tint: const Color(0xFFE8F4FC),
            iconColor: const Color(0xFF0369A1),
            title: 'Tinjau pesanan',
            subtitle: 'Pantau pembayaran, kurir, dan tinjauan kirim.',
            onTap: () => onNavigate(AdminPreviewPage.orders),
          ),
          const SizedBox(height: 10),
          _quickLink(
            icon: Icons.storefront_rounded,
            tint: const Color(0xFFFFF4DE),
            iconColor: const Color(0xFFB45309),
            title: 'Toko pengiriman',
            subtitle: 'Lihat titik asal pengiriman dan status lokasi.',
            onTap: () => onNavigate(AdminPreviewPage.stores),
          ),
          const SizedBox(height: 10),
          _quickLink(
            icon: localReview ? Icons.insights_rounded : Icons.info_rounded,
            tint: const Color(0xFFF3EEFE),
            iconColor: const Color(0xFF6D28D9),
            title: localReview ? 'Kinerja toko' : 'Tentang workspace',
            subtitle: localReview
                ? 'Lihat penjualan dan kinerja layanan.'
                : 'Standar keamanan, privasi, dan info sistem.',
            onTap: () => onNavigate(
              localReview ? AdminPreviewPage.analytics : AdminPreviewPage.about,
            ),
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
            if (localReview) _priorities() else quickAccess,
            const SizedBox(height: 16),
            if (localReview)
              quickAccess
            else
              buildReadiness(compact: compactRow),
          ],
        );
      },
    );
  }

  Widget _quickLink({
    required IconData icon,
    required Color tint,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return _AdminQuickLinkTile(
      icon: icon,
      tint: tint,
      iconColor: iconColor,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
    );
  }
}

class _AdminQuickLinkTile extends StatefulWidget {
  const _AdminQuickLinkTile({
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color tint;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  State<_AdminQuickLinkTile> createState() => _AdminQuickLinkTileState();
}

class _AdminQuickLinkTileState extends State<_AdminQuickLinkTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: _hovered ? AdminTokens.mintSoft : AdminTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(13),
          child: AnimatedContainer(
            duration: reduced
                ? Duration.zero
                : const Duration(milliseconds: 170),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: _hovered ? AdminTokens.mintBorder : AdminTokens.border,
              ),
            ),
            child: Row(
              children: [
                AnimatedScale(
                  scale: !reduced && _hovered ? 1.07 : 1.0,
                  duration: const Duration(milliseconds: 170),
                  curve: Curves.easeOutBack,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: widget.tint,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: Icon(widget.icon, size: 20, color: widget.iconColor),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title, style: AdminTokens.cardTitleStyle),
                      const SizedBox(height: 1),
                      Text(
                        widget.subtitle,
                        style: const TextStyle(
                          color: AdminTokens.muted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedSlide(
                  offset: !reduced && _hovered
                      ? const Offset(0.18, 0)
                      : Offset.zero,
                  duration: const Duration(milliseconds: 170),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: _hovered ? AdminTokens.teal : AdminTokens.subtle,
                  ),
                ),
              ],
            ),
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
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.compact,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final info = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: AdminTokens.mintSoft,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 16, color: AdminTokens.teal),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AdminTokens.cardTitleStyle),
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
