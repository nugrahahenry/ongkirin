import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/ui_palette.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../core/widgets/ongkirin_skeleton.dart';
import '../../core/widgets/asset_artwork.dart';
import '../../core/widgets/product_artwork_placeholder.dart';
import '../../data/models/catalog_page.dart';
import '../../data/models/product.dart';
import '../catalog/catalog_controller.dart';
import '../catalog/catalog_product_card.dart';
import '../commerce/commerce_controller.dart';

class HomeLandingScreen extends StatefulWidget {
  final CatalogController catalogController;
  final CommerceController commerceController;
  final ValueChanged<String?> onOpenCommerce;
  final ValueChanged<String>? onSearchCommerce;
  final VoidCallback onOpenAccount;
  final ValueChanged<Product> onOpenProduct;
  final VoidCallback? onOpenCalculator;
  final VoidCallback? onOpenCart;
  final VoidCallback? onOpenOrders;
  final Widget? orderBell;

  const HomeLandingScreen({
    super.key,
    required this.catalogController,
    required this.commerceController,
    required this.onOpenCommerce,
    this.onSearchCommerce,
    required this.onOpenAccount,
    required this.onOpenProduct,
    this.onOpenCalculator,
    this.onOpenCart,
    this.onOpenOrders,
    this.orderBell,
  });

  @override
  State<HomeLandingScreen> createState() => _HomeLandingScreenState();
}

class _HomeLandingScreenState extends State<HomeLandingScreen> {
  static const _heroBackground =
      'assets/hero/hero-home-journey-landscape-1024.webp';
  static const _heroForeground =
      'assets/hero/hero-home-signature-hug-foreground-512.webp';
  static const _sellerEssentialsCampaign =
      'assets/campaigns/campaign-seller-essentials-512-opt.webp';
  static const _quickSearchSuggestions = <String>[
    'Kardus',
    'Lakban',
    'Bubble wrap',
    'Printer thermal',
    'Gift box',
  ];
  final _pendingProductIds = <String>{};
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  bool _searchFocused = false;

  CatalogController get catalog => widget.catalogController;
  CommerceController get commerce => widget.commerceController;

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(() {
      if (mounted && _searchFocused != _searchFocusNode.hasFocus) {
        setState(() => _searchFocused = _searchFocusNode.hasFocus);
      }
    });
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _submitSearch([String? overrideQuery]) {
    final query = (overrideQuery ?? _searchController.text).trim();
    if (overrideQuery != null) {
      _searchController.text = query;
      _searchController.selection = TextSelection.collapsed(
        offset: query.length,
      );
    }
    _searchFocusNode.unfocus();
    final handler = widget.onSearchCommerce;
    if (handler != null) {
      handler(query);
      return;
    }
    catalog.load(
      nextQuery: catalog.query.copyWith(
        query: query,
        categorySlug: null,
        categorySlugs: const {},
        collectionId: null,
      ),
    );
    widget.onOpenCommerce(null);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: catalog,
      builder: (context, _) {
        return AnimatedBuilder(
          animation: commerce,
          builder: (context, _) {
            final isDesktop =
                MediaQuery.sizeOf(context).width >= AppSizes.wideBreakpoint;
            return Scaffold(
              appBar: OngkirinHeader(
                title: 'Ongkirin',
                titleWidget: isDesktop
                    ? const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Beranda',
                            style: TextStyle(
                              color: AppColors.navy900,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                          Text(
                            'Semua kebutuhan paket & seller dalam satu tempat',
                            style: TextStyle(
                              color: AppColors.slate500,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      )
                    : const OngkirinBrandMark(),
                light: true,
                backgroundAsset:
                    'assets/brand/motifs/brand-bg-header-wave-mint.png',
                actions: [
                  ?widget.orderBell,
                  HeaderPillAction(
                    tooltip: 'Perbarui katalog',
                    icon: Icons.refresh_rounded,
                    onPressed: () {
                      if (!catalog.isLoading && !catalog.isRefreshing) {
                        catalog.load(refresh: true);
                        catalog.loadCategories();
                      }
                    },
                  ),
                  HeaderPillAction(
                    tooltip: 'Keranjang',
                    icon: Icons.shopping_bag_outlined,
                    badgeCount: commerce.cart.itemCount,
                    onPressed:
                        widget.onOpenCart ?? () => widget.onOpenCommerce(null),
                  ),
                  const SizedBox(width: AppSpacing.md),
                ],
              ),
              body: SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppSizes.contentMaxWidth,
                    ),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.lg,
                        104,
                      ),
                      children: [
                        _buildSearchPrompt(),
                        const SizedBox(height: AppSpacing.lg),
                        _buildHero(),
                        const SizedBox(height: AppSpacing.lg),
                        _buildQuickActions(),
                        const SizedBox(height: AppSpacing.lg),
                        _buildCategories(),
                        const SizedBox(height: AppSpacing.xl),
                        if (catalog
                                .collectionProducts('seller-essentials')
                                .isNotEmpty ||
                            catalog
                                .collectionProducts('bundling-pilihan')
                                .isNotEmpty) ...[
                          _buildCollections(),
                          const SizedBox(height: AppSpacing.xl),
                        ],
                        _buildFeaturedProducts(),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSearchPrompt() {
    final hasText = _searchController.text.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: _searchFocused
                  ? AppColors.teal700
                  : const Color(0xFFD5E5DF),
              width: _searchFocused ? 1.8 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: _searchFocused
                    ? AppColors.teal700.withAlpha(28)
                    : AppColors.navy900.withAlpha(10),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              const SizedBox(width: AppSpacing.md),
              const Icon(
                Icons.search_rounded,
                color: AppColors.navy900,
                size: 24,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Semantics(
                  textField: true,
                  label: 'Cari perlengkapan kirim atau hadiah',
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    textInputAction: TextInputAction.search,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _submitSearch(),
                    decoration: const InputDecoration(
                      hintText: 'Cari perlengkapan kirim atau hadiah...',
                      hintStyle: TextStyle(
                        color: AppColors.slate500,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
              ),
              if (hasText)
                IconButton(
                  tooltip: 'Hapus pencarian',
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                  icon: const Icon(
                    Icons.clear_rounded,
                    size: 20,
                    color: AppColors.slate500,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(52, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _submitSearch,
                  child: const Text(
                    'Cari',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_searchFocused || hasText) ...[
          const SizedBox(height: AppSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final term in _quickSearchSuggestions)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs + 2),
                    child: ActionChip(
                      backgroundColor: AppColors.mint.withAlpha(180),
                      side: const BorderSide(color: Color(0xFFC8E7DC)),
                      avatar: const Icon(
                        Icons.search_rounded,
                        size: 16,
                        color: AppColors.teal700,
                      ),
                      label: Text(
                        term,
                        style: const TextStyle(
                          color: AppColors.navy900,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () => _submitSearch(term),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHero() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final stackVertically = constraints.maxWidth < 310 || textScale >= 1.3;
        final minHeight = constraints.maxWidth >= 600 ? 218.0 : 172.0;
        final copy = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Kemas. Kirim. Tenang.',
              style: TextStyle(
                color: AppColors.navy900,
                fontSize: 25,
                height: 1.08,
                fontWeight: FontWeight.w800,
                fontStyle: FontStyle.italic,
                letterSpacing: -.7,
              ),
            ),
            const SizedBox(height: AppSpacing.xs + 2),
            const Text(
              'Perlengkapan kirim dan cek ongkir dalam satu tempat.',
              style: TextStyle(
                color: UiPalette.textSecondary,
                height: 1.38,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSizes.minTouch),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 10,
                  ),
                ),
                onPressed: () => widget.onOpenCommerce(null),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: const Text(
                  'Buka toko',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        );

        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card + 4),
            boxShadow: [
              BoxShadow(
                color: AppColors.teal700.withAlpha(24),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.card + 4),
            child: Container(
              constraints: BoxConstraints(minHeight: minHeight),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFD9F3EA), Color(0xFFEDF9F4)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: const Color(0xFFC8E7DC)),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      _heroBackground,
                      fit: BoxFit.cover,
                      alignment: Alignment.centerRight,
                      errorBuilder: (_, _, _) =>
                          const ColoredBox(color: AppColors.mint),
                    ),
                  ),
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xD9E6F7F2),
                            Color(0xA6E6F7F2),
                            Color(0x00E6F7F2),
                          ],
                          stops: [0, .38, .66],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                      ),
                    ),
                  ),
                  if (stackVertically)
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          copy,
                          const SizedBox(height: AppSpacing.md),
                          Align(
                            alignment: Alignment.centerRight,
                            child: SizedBox(
                              height: 136,
                              width: 176,
                              child: AssetArtwork(
                                assetPath: _heroForeground,
                                decorative: true,
                                fit: BoxFit.contain,
                                fallbackBuilder: (_) =>
                                    const OngkirinParcelIllustration(
                                      compact: true,
                                    ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Positioned(
                      right: constraints.maxWidth >= 600 ? 16 : -2,
                      top: 2,
                      bottom: 0,
                      width: constraints.maxWidth >= 600
                          ? minHeight * 1.24
                          : minHeight * 1.08,
                      child: AssetArtwork(
                        assetPath: _heroForeground,
                        decorative: true,
                        fit: BoxFit.contain,
                        alignment: Alignment.bottomRight,
                        fallbackBuilder: (_) =>
                            const OngkirinParcelIllustration(compact: true),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.lg,
                        AppSpacing.lg,
                        AppSpacing.md,
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: constraints.maxWidth >= 600
                              ? constraints.maxWidth * .54
                              : constraints.maxWidth * .55,
                          child: copy,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildQuickActions() {
    final actions = [
      if (widget.onOpenCalculator != null)
        (
          Icons.local_shipping_outlined,
          'Cek Ongkir',
          'Bandingkan tarif',
          widget.onOpenCalculator!,
          AppColors.teal700,
          AppColors.mint,
        ),
      (
        Icons.shopping_bag_outlined,
        'Keranjang',
        commerce.cart.itemCount > 0
            ? '${commerce.cart.itemCount} barang'
            : 'Lihat belanjaan',
        widget.onOpenCart ?? () => widget.onOpenCommerce(null),
        AppColors.warning,
        AppColors.warningSurface,
      ),
      (
        Icons.receipt_long_outlined,
        'Pesanan',
        'Pantau status',
        widget.onOpenOrders ?? widget.onOpenAccount,
        const Color(0xFF315C99),
        const Color(0xFFE9F2FF),
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final stack = box.maxWidth / scale < 296;
        final compact = !stack && box.maxWidth / scale < 624;
        final width = stack
            ? box.maxWidth
            : (box.maxWidth - 8 * (actions.length - 1)) / actions.length;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (icon, title, subtitle, action, ink, surface) in actions)
              SizedBox(
                width: width,
                child: Material(
                  color: surface,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: action,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 4 : 14,
                        vertical: 12,
                      ),
                      child: compact
                          ? Column(
                              children: [
                                Icon(icon, color: ink, size: 24),
                                const SizedBox(height: 5),
                                Text(
                                  title,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.navy900,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Icon(icon, color: ink),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.navy900,
                                        ),
                                      ),
                                      Text(
                                        subtitle,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: UiPalette.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: ink,
                                  size: 18,
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildCategories() {
    const categoryPalette = [
      Color(0xFFFFF2DF),
      Color(0xFFE7F5FA),
      Color(0xFFFFF0DD),
      Color(0xFFE8F6F4),
      Color(0xFFF6ECFF),
      Color(0xFFFFEDEF),
      Color(0xFFFFF2DF),
    ];
    final domainCategories = catalog.categories.isEmpty
        ? ongkirinDefaultCategoryShortcuts
        : catalog.categories
              .take(7)
              .toList(growable: false)
              .asMap()
              .entries
              .map(
                (entry) => OngkirinCategoryShortcut(
                  label: entry.value.name,
                  slug: entry.value.slug,
                  icon: _categoryIcon(entry.value.slug),
                  tint: categoryPalette[entry.key % categoryPalette.length],
                ),
              )
              .toList(growable: false);
    final categories = [
      ...domainCategories,
      const OngkirinCategoryShortcut(
        label: 'Semua',
        slug: '',
        icon: Icons.grid_view_rounded,
        tint: Color(0xFFE8F6F4),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Jelajahi kategori',
                style: TextStyle(
                  color: AppColors.navy900,
                  fontSize: 18.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.3,
                  height: 1.2,
                ),
              ),
            ),
            TextButton(
              onPressed: () => widget.onOpenCommerce(null),
              child: const Text(
                'Lihat semua',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final columns = textScale >= 1.7
                ? 2
                : constraints.maxWidth >= 336
                ? 4
                : constraints.maxWidth >= 240
                ? 3
                : 2;
            final gap = AppSpacing.sm;
            final rows = <Widget>[];
            for (var i = 0; i < categories.length; i += columns) {
              final end = (i + columns).clamp(0, categories.length);
              final rowItems = categories.sublist(i, end);
              if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
              rows.add(
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var j = 0; j < columns; j++) ...[
                        if (j > 0) SizedBox(width: gap),
                        Expanded(
                          child: j < rowItems.length
                              ? _categoryTile(
                                  name: rowItems[j].label,
                                  slug: rowItems[j].slug,
                                  icon: rowItems[j].icon,
                                  assetPath: ongkirinCategoryAsset(
                                    rowItems[j].slug,
                                  ),
                                  onTap: () => widget.onOpenCommerce(
                                    rowItems[j].slug.isEmpty
                                        ? null
                                        : rowItems[j].slug,
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }
            return Column(children: rows);
          },
        ),
      ],
    );
  }

  Widget _categoryTile({
    required String name,
    required String slug,
    required IconData icon,
    String? assetPath,
    required VoidCallback onTap,
  }) {
    final gradient = ongkirinCategoryGradient(slug);
    final accent = ongkirinCategoryAccent(slug);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: Colors.white.withAlpha(220), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(8),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xs,
              AppSpacing.sm + 2,
              AppSpacing.xs,
              AppSpacing.sm,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  height: 52,
                  child: Center(
                    child: assetPath == null
                        ? Icon(icon, color: accent, size: 32)
                        : Image.asset(
                            assetPath,
                            width: 52,
                            height: 52,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) =>
                                Icon(icon, color: accent, size: 32),
                          ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.navy900,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCollections() {
    final sellerEssentials = EditorialCollections.byId('seller-essentials');
    final bundlingProducts = catalog
        .collectionProducts('bundling-pilihan')
        .take(3)
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (sellerEssentials != null &&
            catalog.collectionProducts(sellerEssentials.id).isNotEmpty) ...[
          _buildSellerEssentials(sellerEssentials),
          if (bundlingProducts.isNotEmpty)
            const SizedBox(height: AppSpacing.xl),
        ],
        if (bundlingProducts.isNotEmpty) ...[
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Bundling Pilihan',
                  style: TextStyle(
                    color: AppColors.navy900,
                    fontSize: 18.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.3,
                    height: 1.2,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => widget.onOpenCommerce('bundling-pilihan'),
                child: const Text(
                  'Lihat semua',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: bundlingProducts.asMap().entries.map((entry) {
                const colors = [
                  AppColors.mint,
                  Color(0xFFFFF2DF),
                  Color(0xFFFFEDEF),
                ];
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: _buildBundleCard(
                    entry.value,
                    colors[entry.key % colors.length],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSellerEssentials(EditorialCollection collection) {
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.teal700.withAlpha(24),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.teal700.withAlpha(42)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.teal700,
                  shape: BoxShape.circle,
                ),
                child: SizedBox(width: 6, height: 6),
              ),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  'SELLER ESSENTIALS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.teal700,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .7,
                    height: 1,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm + 2),
        const Text(
          'Siap jualan,\nsiap tumbuh.',
          style: TextStyle(
            color: AppColors.navy900,
            fontSize: 24,
            height: 1.08,
            fontWeight: FontWeight.w800,
            letterSpacing: -.65,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        const Text(
          'Perlengkapan pilihan untuk bisnis yang terus berkembang.',
          style: TextStyle(
            color: UiPalette.textSecondary,
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            height: 1.4,
          ),
        ),
        const SizedBox(height: AppSpacing.md + 2),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md + 2,
              vertical: 11,
            ),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              letterSpacing: -.1,
            ),
          ),
          onPressed: () => widget.onOpenCommerce(collection.id),
          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
          label: const Text('Jelajahi koleksi'),
        ),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF6F2E9), Color(0xFFEDE5D5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        border: Border.all(color: const Color(0xFFE3DAC8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(12),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => widget.onOpenCommerce(collection.id),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked = constraints.maxWidth < 340 || textScale >= 1.5;
                if (stacked) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: copy,
                      ),
                      AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.asset(
                          _sellerEssentialsCampaign,
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(
                              Icons.print_outlined,
                              size: 48,
                              color: AppColors.teal700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }
                final isNarrow = constraints.maxWidth < 600;
                return Stack(
                  children: [
                    Positioned(
                      right: 0,
                      top: 0,
                      bottom: 0,
                      width: constraints.maxWidth * (isNarrow ? .58 : .62),
                      child: Image.asset(
                        _sellerEssentialsCampaign,
                        fit: BoxFit.cover,
                        alignment: Alignment.bottomRight,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: const [
                              Color(0xFFF6F2E9),
                              Color(0xFAF6F2E9),
                              Color(0x00F6F2E9),
                            ],
                            stops: isNarrow
                                ? const [0, .50, .78]
                                : const [0, .42, .66],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: constraints.maxWidth * (isNarrow ? .52 : .48),
                          child: copy,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBundleCard(Product product, Color color) {
    return SizedBox(
      width: 160,
      child: Card(
        color: color,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => widget.onOpenProduct(product),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(aspectRatio: 1.25, child: _productArtwork(product)),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.navy900,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Bundling pilihan',
                  style: TextStyle(color: AppColors.slate500, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _productArtwork(Product product) {
    final imageUrl = product.imageUrl?.trim();
    final uri = imageUrl == null ? null : Uri.tryParse(imageUrl);
    final hasImage =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    if (hasImage) {
      return Image.network(
        uri.toString(),
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => _bundleArtworkPlaceholder(product),
      );
    }
    return _bundleArtworkPlaceholder(product);
  }

  Widget _bundleArtworkPlaceholder(Product product) {
    return ColoredBox(
      color: Colors.white,
      child: ProductArtworkPlaceholder(productName: product.name, iconSize: 34),
    );
  }

  Widget _buildFeaturedProducts() {
    final curated = catalog.collectionProducts('produk-unggulan');
    final products = (curated.isEmpty ? catalog.homeProducts : curated)
        .take(6)
        .toList(growable: false);
    if (products.isEmpty) {
      if (catalog.isLoading) {
        return const OngkirinProductGridSkeleton(count: 4);
      }
      if (catalog.errorMessage != null) {
        return FeatureUnavailablePanel(
          title: 'Produk belum tersedia',
          message: catalog.errorMessage!,
        );
      }
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                curated.isEmpty ? 'Pilihan toko' : 'Produk unggulan',
                style: TextStyle(
                  color: AppColors.navy900,
                  fontSize: 18.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.3,
                  height: 1.2,
                ),
              ),
            ),
            TextButton(
              onPressed: () => widget.onOpenCommerce(null),
              child: const Text(
                'Lihat semua',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final columns = constraints.maxWidth < 312 || textScale >= 1.7
                ? 1
                : constraints.maxWidth >= AppSizes.wideBreakpoint
                ? 4
                : constraints.maxWidth >= AppSizes.compactBreakpoint
                ? 3
                : 2;
            final gap = AppSpacing.md;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: products
                  .map(
                    (product) => SizedBox(
                      width: width,
                      child: CatalogProductCard(
                        product: product,
                        isSignedIn: commerce.service.isSignedIn,
                        pending: _pendingProductIds.contains(product.id),
                        onAdd: () => _addToCart(product),
                        onOpenAccount: widget.onOpenAccount,
                        onOpenDetail: () => widget.onOpenProduct(product),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }

  Future<void> _addToCart(Product product) async {
    if (!commerce.service.isSignedIn) {
      widget.onOpenAccount();
      return;
    }
    if (_pendingProductIds.contains(product.id)) return;
    setState(() => _pendingProductIds.add(product.id));
    await commerce.addProductToCart(productId: product.id);
    if (!mounted) return;
    setState(() => _pendingProductIds.remove(product.id));
    final message = commerce.errorMessage == null
        ? '${product.name} ditambahkan ke keranjang.'
        : commerce.errorMessage!;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  IconData _categoryIcon(String slug) {
    switch (slug) {
      case 'kemasan':
        return Icons.inventory_2_outlined;
      case 'pelindung':
        return Icons.shield_outlined;
      case 'perekat':
        return Icons.link_rounded;
      case 'alat-seller':
        return Icons.handyman_outlined;
      case 'label-branding':
        return Icons.label_outline_rounded;
      case 'gift-hampers':
        return Icons.redeem_outlined;
      case 'paket-bundling':
        return Icons.all_inbox_outlined;
      default:
        return Icons.category_outlined;
    }
  }
}
