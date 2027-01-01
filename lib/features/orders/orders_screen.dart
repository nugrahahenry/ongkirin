import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../core/formatting/formatters.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../core/widgets/ongkirin_skeleton.dart';
import '../../core/widgets/studio_hero_banner.dart';
import '../../data/models/order_detail.dart';
import '../../data/models/order_summary.dart';
import '../../data/repositories/fulfillment_repository.dart';
import '../../data/services/supabase_rest_service.dart';
import '../commerce/commerce_controller.dart';
import '../payment/payment_controller.dart';
import 'order_detail_screen.dart';
import 'orders_controller.dart';

class OrdersScreen extends StatefulWidget {
  final OrdersController controller;
  final SupabaseRestService service;
  final PaymentController paymentController;
  final CommerceController commerceController;
  final VoidCallback onOpenAccount;
  final OrderStatusGroup? initialFilter;

  const OrdersScreen({
    super.key,
    required this.controller,
    required this.service,
    required this.paymentController,
    required this.commerceController,
    required this.onOpenAccount,
    this.initialFilter,
  });

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  StreamSubscription? _sessionSubscription;
  OrderStatusGroup? _filter;
  final _searchController = TextEditingController();
  String _query = '';
  AppLifecycleListener? _listener;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    if (SupabaseConfig.orderOperations &&
        SupabaseConfig.e7OrdersEnabled &&
        FulfillmentRepository.featureEnabled) {
      _listener = AppLifecycleListener(
        onResume: () {
          if (widget.service.isSignedIn &&
              ModalRoute.of(context)?.isCurrent == true) {
            widget.controller.load(refresh: true);
          }
        },
      );
    }
    _sessionSubscription = widget.service.sessionChanges.listen((_) {
      if (!mounted) return;
      widget.controller.clearForAccountChange();
      if (widget.service.isSignedIn && SupabaseConfig.e7OrdersEnabled) {
        widget.controller.load();
      }
      setState(() {});
    });
    if (widget.service.isSignedIn && SupabaseConfig.e7OrdersEnabled) {
      widget.controller.load();
    }
  }

  @override
  void dispose() {
    _listener?.dispose();
    _searchController.dispose();
    final subscription = _sessionSubscription;
    if (subscription != null) unawaited(subscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isDesktop =
            MediaQuery.sizeOf(context).width >= AppSizes.wideBreakpoint;
        return Scaffold(
          appBar: OngkirinHeader(
            title: 'Riwayat Pesanan',
            titleWidget: isDesktop
                ? const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Pesanan',
                        style: TextStyle(
                          color: AppColors.navy900,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        'Riwayat transaksi & status pembayaran',
                        style: TextStyle(
                          color: AppColors.slate500,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  )
                : const OngkirinBrandMark(compact: true),
            light: true,
            backgroundAsset:
                'assets/brand/motifs/brand-bg-header-wave-mint.png',
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: _buildBody(),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody() {
    if (!widget.service.isSignedIn) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          _buildOrdersIntro(),
          const SizedBox(height: AppSpacing.md),
          AuthRequiredPanel(
            title: 'Masuk untuk melihat pesanan',
            message:
                'Riwayat pesanan hanya dibaca dari akun yang sedang aktif.',
            onSignIn: widget.onOpenAccount,
          ),
        ],
      );
    }
    if (!SupabaseConfig.e7OrdersEnabled) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          _buildOrdersIntro(),
          const SizedBox(height: AppSpacing.md),
          const FeatureUnavailablePanel(
            title: 'Riwayat pesanan segera hadir',
            message:
                'Daftar dan status pesanan akunmu sedang disiapkan sebelum diaktifkan.',
          ),
        ],
      );
    }
    if (widget.controller.isLoading && widget.controller.orders.isEmpty) {
      return const OngkirinOrdersSkeleton();
    }
    if (widget.controller.errorMessage != null &&
        widget.controller.orders.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          EmptyState(
            title: 'Pesanan belum dapat dimuat',
            message: widget.controller.errorMessage!,
            icon: Icons.error_outline_rounded,
            artworkAsset: 'assets/states/state-general-error-512.webp',
            artworkLabel: 'Ilustrasi kendala saat memuat pesanan',
            onAction: () => widget.controller.load(refresh: true),
            actionLabel: 'Coba lagi',
          ),
        ],
      );
    }
    final q = _query.trim().toLowerCase();
    final filtered = widget.controller.orders
        .where((order) {
          final groupMatch = _filter == null || order.statusGroup == _filter;
          if (!groupMatch) return false;
          if (q.isEmpty) return true;
          final courier = [
            order.courierName,
            order.courierService,
          ].whereType<String>().join(' ').toLowerCase();
          return order.invoiceNumber.toLowerCase().contains(q) ||
              courier.contains(q) ||
              orderStatusLabel(order.statusKind).toLowerCase().contains(q);
        })
        .toList(growable: false);
    return RefreshIndicator(
      onRefresh: () => widget.controller.load(refresh: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          120,
        ),
        children: [
          _buildOrdersIntro(),
          const SizedBox(height: AppSpacing.md),
          if (widget.controller.orders.isNotEmpty) ...[
            _buildSearchBar(),
            const SizedBox(height: AppSpacing.sm + 2),
          ],
          _buildFilters(),
          const SizedBox(height: AppSpacing.md),
          AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            child: filtered.isEmpty
                ? EmptyState(
                    key: const ValueKey('orders-filter-empty'),
                    title: _query.trim().isNotEmpty
                        ? 'Pesanan tidak ditemukan'
                        : 'Tidak ada pesanan pada filter ini',
                    message: _query.trim().isNotEmpty
                        ? 'Coba kata kunci lain atau hapus pencarian.'
                        : 'Pilih filter lain untuk melihat riwayat yang tersedia.',
                    icon: _query.trim().isNotEmpty
                        ? Icons.search_off_rounded
                        : Icons.receipt_long_outlined,
                    onAction: _query.trim().isNotEmpty
                        ? () {
                            _searchController.clear();
                            setState(() => _query = '');
                          }
                        : null,
                    actionLabel: 'Hapus pencarian',
                  )
                : Column(
                    key: ValueKey(
                      'orders-filter-${_filter?.name ?? "all"}-$_query',
                    ),
                    children: filtered.map(_buildOrderCard).toList(),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrdersIntro() {
    final orders = widget.controller.orders;
    final signedIn = widget.service.isSignedIn;
    final enabled = SupabaseConfig.e7OrdersEnabled;
    final chips = <StudioHeroMetaChip>[
      if (signedIn && enabled && orders.isNotEmpty) ...[
        StudioHeroMetaChip(
          icon: Icons.receipt_long_outlined,
          label: '${orders.length} pesanan',
          emphasized: true,
        ),
        if (orders.any((o) => o.statusGroup == OrderStatusGroup.pending))
          StudioHeroMetaChip(
            icon: Icons.schedule_rounded,
            label:
                '${orders.where((o) => o.statusGroup == OrderStatusGroup.pending).length} menunggu',
          ),
        if (orders.any((o) => o.statusGroup == OrderStatusGroup.processing))
          StudioHeroMetaChip(
            icon: Icons.local_shipping_outlined,
            label:
                '${orders.where((o) => o.statusGroup == OrderStatusGroup.processing).length} diproses',
          ),
      ] else if (signedIn && enabled)
        const StudioHeroMetaChip(
          icon: Icons.verified_outlined,
          label: 'Terhubung ke akun',
        )
      else if (!signedIn)
        const StudioHeroMetaChip(
          icon: Icons.lock_outline_rounded,
          label: 'Masuk untuk sinkron',
        )
      else
        const StudioHeroMetaChip(
          icon: Icons.hourglass_empty_rounded,
          label: 'Segera aktif',
        ),
    ];

    return StudioHeroBanner(
      key: const ValueKey('orders-studio-hero'),
      eyebrow: 'Aktivitas Belanja',
      eyebrowIcon: Icons.receipt_long_outlined,
      title: 'Riwayat Pesanan',
      subtitle: 'Pantau pembayaran dan perkembangan setiap paketmu.',
      smallBackgroundAsset:
          'assets/hero_studio_preview/bg-hero-orders-landscape-768.webp',
      largeBackgroundAsset:
          'assets/hero_studio_preview/bg-hero-orders-landscape-1536.webp',
      typography: StudioHeroTypography.frostedPlate,
      metaChips: chips,
      contentMinHeightCompact: 138,
      contentMinHeightTablet: 162,
      contentMinHeightDesktop: 176,
      copyWidthFraction: 0.62,
    );
  }

  Widget _buildSearchBar() {
    return TextField(
      controller: _searchController,
      onChanged: (value) => setState(() => _query = value),
      decoration: InputDecoration(
        isDense: true,
        hintText: 'Cari nomor invoice atau kurir...',
        prefixIcon: const Icon(
          Icons.search_rounded,
          size: 20,
          color: AppColors.slate500,
        ),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                onPressed: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: const BorderSide(color: Color(0xFFD7EAE3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: const BorderSide(color: Color(0xFFD7EAE3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: const BorderSide(color: AppColors.teal700),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    final orders = widget.controller.orders;
    int countFor(OrderStatusGroup? group) => group == null
        ? orders.length
        : orders.where((o) => o.statusGroup == group).length;

    final filters = <(String, OrderStatusGroup?, IconData, Color)>[
      ('Semua', null, Icons.apps_rounded, AppColors.teal700),
      (
        'Menunggu bayar',
        OrderStatusGroup.pending,
        Icons.schedule_rounded,
        const Color(0xFFD97706),
      ),
      (
        FulfillmentRepository.featureEnabled ? 'Diproses & kirim' : 'Diproses',
        OrderStatusGroup.processing,
        Icons.local_shipping_outlined,
        const Color(0xFF0284C7),
      ),
      (
        'Selesai',
        OrderStatusGroup.completed,
        Icons.check_circle_outline_rounded,
        const Color(0xFF059669),
      ),
      (
        'Dibatalkan',
        OrderStatusGroup.cancelled,
        Icons.cancel_outlined,
        AppColors.slate500,
      ),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((entry) {
          final selected = _filter == entry.$2;
          final count = countFor(entry.$2);
          return Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: _ConsumerOrderFilterCard(
              label: entry.$1,
              icon: entry.$3,
              accent: entry.$4,
              count: count,
              selected: selected,
              onTap: () => setState(() => _filter = entry.$2),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildOrderCard(OrderSummary order) {
    final label = orderStatusLabel(order.statusKind);
    final createdAt = order.createdAt?.toLocal();
    final createdLabel = createdAt == null
        ? 'Tanggal belum tersedia'
        : 'Dibuat ${createdAt.day.toString().padLeft(2, '0')}/${createdAt.month.toString().padLeft(2, '0')}/${createdAt.year}';
    final courier = [
      order.courierName,
      order.courierService,
    ].whereType<String>().where((value) => value.trim().isNotEmpty).join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => OrderDetailScreen(
                orderId: order.id,
                controller: widget.controller,
                paymentController: widget.paymentController,
                commerceController: widget.commerceController,
              ),
            ),
          ),
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final textScale =
                        MediaQuery.textScalerOf(context).scale(14) / 14;
                    final stackStatus =
                        constraints.maxWidth < 340 || textScale >= 1.4;
                    final statusChip = _StatusLabel(
                      label: label,
                      kind: order.statusKind,
                    );
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [AppColors.mint, Color(0xFFCCEBE0)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(AppRadii.input),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.inventory_2_outlined,
                            color: AppColors.teal700,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                order.invoiceNumber.trim().isEmpty
                                    ? 'Nomor pesanan belum tersedia'
                                    : order.invoiceNumber,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                createdLabel,
                                style: const TextStyle(
                                  color: AppColors.slate500,
                                  fontSize: 12,
                                ),
                              ),
                              if (stackStatus) ...[
                                const SizedBox(height: AppSpacing.sm),
                                statusChip,
                              ],
                            ],
                          ),
                        ),
                        if (!stackStatus) ...[
                          const SizedBox(width: AppSpacing.sm),
                          statusChip,
                        ],
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                if (courier.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    courier,
                    style: const TextStyle(
                      color: AppColors.slate500,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    const Text(
                      'Total',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      OngkirinFormatters.idr(order.total),
                      style: const TextStyle(
                        color: AppColors.teal700,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'Lihat detail',
                    style: TextStyle(
                      color: AppColors.teal700,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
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

class _StatusLabel extends StatelessWidget {
  final String label;
  final OrderStatusKind kind;

  const _StatusLabel({required this.label, required this.kind});

  @override
  Widget build(BuildContext context) {
    final isReview = kind == OrderStatusKind.review;
    final color = isReview ? AppColors.warning : AppColors.teal700;
    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withAlpha(22),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withAlpha(55)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConsumerOrderFilterCard extends StatelessWidget {
  const _ConsumerOrderFilterCard({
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
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: reduced ? Duration.zero : const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        constraints: const BoxConstraints(minWidth: 118),
        decoration: BoxDecoration(
          gradient: selected
              ? LinearGradient(
                  colors: [
                    Color.alphaBlend(accent.withAlpha(30), Colors.white),
                    Colors.white,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: selected ? null : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? accent : const Color(0xFFDCEBE5),
            width: selected ? 1.5 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: accent.withAlpha(34),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [
                  BoxShadow(
                    color: AppColors.navy900.withAlpha(8),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: selected ? accent : accent.withAlpha(24),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          icon,
                          size: 15,
                          color: selected ? Colors.white : accent,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$count',
                        style: const TextStyle(
                          color: AppColors.navy900,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? AppColors.navy900 : AppColors.slate500,
                      fontSize: 11.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
