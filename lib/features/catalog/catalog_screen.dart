import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/ui_palette.dart';
import '../../core/widgets/asset_artwork.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../core/widgets/ongkirin_skeleton.dart';
import '../../data/models/catalog_query.dart';
import '../../data/models/catalog_page.dart';
import '../../data/models/product.dart';
import '../commerce/commerce_controller.dart';
import '../commerce/cart_screen.dart';
import 'catalog_controller.dart';
import 'catalog_filter_sheet.dart';
import 'catalog_product_card.dart';

class CatalogScreen extends StatefulWidget {
  final CatalogController catalogController;
  final CommerceController commerceController;
  final VoidCallback onOpenAccount;
  final ValueChanged<Product> onOpenProduct;
  final VoidCallback? onOpenCart;

  const CatalogScreen({
    super.key,
    required this.catalogController,
    required this.commerceController,
    required this.onOpenAccount,
    required this.onOpenProduct,
    this.onOpenCart,
  });

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  late final TextEditingController _searchController;
  final _scrollController = ScrollController();
  final _browseKey = GlobalKey();
  final _pendingProductIds = <String>{};
  bool _showAll = false;
  bool _campaignsPrecached = false;

  static const _supplyHeroBackground =
      'assets/hero/hero-supply-packing-studio-background-1536.webp';
  static const _supplyHeroForeground =
      'assets/hero/hero-supply-packing-specialist-foreground-512.webp';
  static const _campaignAssets = <String>[
    'assets/campaigns/campaign-seller-essentials-512-opt.webp',
    'assets/campaigns/campaign-koleksi-hadiah-512-opt.webp',
    'assets/campaigns/campaign-bundling-pilihan-512-opt.webp',
    'assets/campaigns/campaign-saatnya-restock-512-opt.webp',
  ];

  CatalogController get catalog => widget.catalogController;
  CommerceController get commerce => widget.commerceController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: catalog.query.query);
    catalog.addListener(_syncExternalSearchQuery);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) catalog.initialize();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_campaignsPrecached) {
      _campaignsPrecached = true;
      for (final asset in _campaignAssets) {
        precacheImage(AssetImage(asset), context);
      }
    }
  }

  CatalogQuery? _lastQuery;
  void _syncExternalSearchQuery() {
    if (_lastQuery != catalog.query) {
      _lastQuery = catalog.query;
      if (_scrollController.hasClients && _scrollController.offset > 0) {
        _scrollController.jumpTo(0);
      }
    }
    final next = catalog.query.query;
    if (_searchController.text != next) {
      _searchController.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      );
    }
  }

  @override
  void dispose() {
    catalog.removeListener(_syncExternalSearchQuery);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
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
                title: 'Toko',
                titleWidget: isDesktop
                    ? const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Ongkirin Supply',
                            style: TextStyle(
                              color: AppColors.navy900,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                          Text(
                            'Perlengkapan packing, jualan, dan hadiah',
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
                    onPressed: _openCart,
                  ),
                  const SizedBox(width: AppSpacing.md),
                ],
              ),
              body: RefreshIndicator(
                onRefresh: () => catalog.load(refresh: true),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppSizes.contentMaxWidth,
                    ),
                    child: ListView(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.lg,
                        120,
                      ),
                      children: [
                        _buildSearchField(),
                        const SizedBox(height: AppSpacing.lg),
                        if (catalog.query == const CatalogQuery()) ...[
                          _buildHero(),
                          const SizedBox(height: AppSpacing.lg),
                          _buildCategoryStrip(),
                          const SizedBox(height: AppSpacing.lg),
                          _buildEditorialCollections(),
                        ] else if (catalog.query.query.isEmpty)
                          _buildCategoryStrip(),
                        if (catalog.query.collectionId != null ||
                            catalog.query.categorySlug != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          _buildContextBanner(),
                        ],
                        if (catalog.query.query.isEmpty)
                          const SizedBox(height: AppSpacing.lg),
                        if (catalog.isRefreshing)
                          const LinearProgressIndicator(),
                        KeyedSubtree(
                          key: _browseKey,
                          child: _buildProductHeader(),
                        ),
                        if (catalog.staleErrorMessage != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          _buildStaleBanner(),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        if (catalog.errorMessage != null &&
                            catalog.products.isEmpty)
                          _buildErrorState()
                        else if (catalog.isLoading && catalog.products.isEmpty)
                          const OngkirinProductGridSkeleton(count: 6)
                        else if (catalog.products.isEmpty)
                          _buildEmptyState()
                        else
                          _buildProductContent(),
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

  Widget _buildHero() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final stackVertically = constraints.maxWidth / textScale < 314;
        final isWide = constraints.maxWidth >= 600;
        final minHeight = isWide ? 216.0 : 156.0;
        final copy = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Bikin setiap paket lebih berarti',
              style: TextStyle(
                color: AppColors.navy900,
                fontSize: 23,
                height: 1.12,
                fontWeight: FontWeight.w900,
                fontStyle: FontStyle.italic,
                letterSpacing: -.5,
              ),
            ),
            const SizedBox(height: AppSpacing.xs + 2),
            const Text(
              'Kemas pesanan dan hadiah dalam satu tempat.',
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
                iconAlignment: IconAlignment.end,
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 10,
                  ),
                ),
                onPressed: () {
                  final target = _browseKey.currentContext;
                  if (target != null) {
                    Scrollable.ensureVisible(
                      target,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                    );
                  } else if (_scrollController.hasClients) {
                    _scrollController.jumpTo(
                      _scrollController.position.viewportDimension * .65,
                    );
                  }
                },
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: const Text(
                  'Jelajahi produk',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        );

        final foregroundArt = AssetArtwork(
          assetPath: _supplyHeroForeground,
          semanticLabel: 'Rin dan Kardus dengan perlengkapan packing',
          fit: BoxFit.contain,
          alignment: Alignment.bottomCenter,
          fallbackBuilder: (_) => OngkirinParcelIllustration(compact: !isWide),
        );

        return ClipRRect(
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
                  child: IgnorePointer(
                    child: Image.asset(
                      _supplyHeroBackground,
                      fit: BoxFit.cover,
                      alignment: Alignment.centerRight,
                      gaplessPlayback: true,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => Image.asset(
                        'assets/brand/motifs/brand-bg-editorial-journey-warm.png',
                        fit: BoxFit.cover,
                        alignment: Alignment.bottomRight,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: stackVertically
                              ? const [
                                  Color(0xF5DFF5EC),
                                  Color(0xE6EDF9F4),
                                  Color(0x70FFF8EC),
                                ]
                              : const [
                                  Color(0xF0DAF4EA),
                                  Color(0xD4EAF8F2),
                                  Color(0x18EAF8F2),
                                ],
                          stops: stackVertically
                              ? const [0, .62, 1]
                              : const [0, .46, .76],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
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
                            height: 132,
                            width: 156,
                            child: foregroundArt,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: minHeight),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          flex: isWide ? 6 : 11,
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              AppSpacing.lg,
                              isWide ? AppSpacing.lg : AppSpacing.md,
                              AppSpacing.xs,
                              isWide ? AppSpacing.lg : AppSpacing.md,
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: copy,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: isWide ? 4 : 9,
                          child: Padding(
                            padding: EdgeInsets.only(
                              top: isWide ? 10 : 8,
                              right: isWide ? AppSpacing.lg : 6,
                            ),
                            child: SizedBox(
                              height: isWide ? 204 : 148,
                              child: Align(
                                alignment: Alignment.bottomRight,
                                child: foregroundArt,
                              ),
                            ),
                          ),
                        ),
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

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onChanged: (value) {
        catalog.scheduleSearch(value);
        setState(() {});
      },
      onSubmitted: catalog.submitSearch,
      decoration: InputDecoration(
        hintText: 'Cari kemasan, perekat, atau hadiah',
        hintStyle: const TextStyle(fontSize: 15, color: AppColors.slate500),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(32)),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(32)),
          borderSide: BorderSide(color: Color(0xFFD5E5DF)),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(32)),
          borderSide: BorderSide(color: AppColors.teal700, width: 2),
        ),
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                onPressed: () {
                  _searchController.clear();
                  catalog.clearSearch();
                  setState(() {});
                },
                icon: const Icon(Icons.clear_rounded),
              ),
      ),
    );
  }

  Widget _buildCategoryStrip() {
    if (catalog.isLoadingCategories && catalog.categories.isEmpty) {
      return const OngkirinCategoryStripSkeleton();
    }
    final categories = catalog.categories.isEmpty
        ? ongkirinDefaultCategoryShortcuts
        : catalog.categories
              .map(
                (category) => OngkirinCategoryShortcut(
                  label: category.name,
                  slug: category.slug,
                  icon: ongkirinCategoryIcon(category.slug),
                  tint: AppColors.mint,
                ),
              )
              .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Jelajahi kategori',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final category in [
                const OngkirinCategoryShortcut(
                  label: 'Semua',
                  slug: '',
                  icon: Icons.grid_view_rounded,
                  tint: AppColors.mint,
                ),
                ...categories,
              ])
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: SizedBox(
                    width: MediaQuery.textScalerOf(context).scale(12) * 6,
                    child: OngkirinCategoryTile(
                      category: category,
                      selected: category.slug.isEmpty
                          ? catalog.query.categorySlug == null &&
                                catalog.query.collectionId == null &&
                                catalog.query.categorySlugs.isEmpty
                          : catalog.query.categorySlug == category.slug,
                      onTap: () => _selectCategory(
                        category.slug.isEmpty ? null : category.slug,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _compactCampaign(_EditorialCardData card) {
    final style = _editorialStyleFor(card.collection.id);
    final asset = style.campaignAsset;
    final fallback = Icon(style.fallbackIcon, color: style.accentColor);
    return Material(
      color: style.baseColor,
      borderRadius: BorderRadius.circular(AppRadii.input),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _selectCollection(card.collection.id),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 8, 0),
              child: Text(
                card.collection.title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: asset == null
                          ? fallback
                          : Image.asset(
                              asset,
                              fit: BoxFit.cover,
                              alignment: Alignment.centerRight,
                              errorBuilder: (_, _, _) => fallback,
                            ),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            style.baseColor,
                            style.baseColor.withAlpha(0),
                          ],
                          stops: const [0, .42],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 6,
                    bottom: 6,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          size: 17,
                          color: style.accentColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditorialCollections() {
    final collections = catalog.visibleCollections.where(
      (item) => item.id != 'saatnya-restock' && item.id != 'produk-unggulan',
    );
    final restock = catalog.collectionProducts('saatnya-restock').isNotEmpty;
    if (collections.isEmpty && !restock) return const SizedBox.shrink();
    final cards = collections
        .map(
          (collection) => _EditorialCardData(
            collection: collection,
            count: catalog.collectionProducts(collection.id).length,
          ),
        )
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pilihan untuk kebutuhanmu',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.navy900,
            letterSpacing: -.2,
          ),
        ),
        const SizedBox(height: AppSpacing.sm + 2),
        LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final gap = AppSpacing.sm + 2;
            final isDesktop = constraints.maxWidth >= 840 && textScale < 1.35;
            final isTablet =
                constraints.maxWidth >= 560 && !isDesktop && textScale < 1.35;

            if (!isDesktop &&
                !isTablet &&
                textScale < 1.35 &&
                constraints.maxWidth / textScale >= 320 &&
                cards.length > 1) {
              return Column(
                children: [
                  SizedBox(
                    height: 116 * textScale.clamp(1.0, 1.35),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final card in cards) ...[
                          if (card != cards.first)
                            const SizedBox(width: AppSpacing.sm),
                          Expanded(child: _compactCampaign(card)),
                        ],
                      ],
                    ),
                  ),
                  if (restock) ...[
                    SizedBox(height: gap),
                    Material(
                      color: AppColors.mint,
                      borderRadius: BorderRadius.circular(AppRadii.input),
                      child: ListTile(
                        leading: Image.asset(
                          _campaignAssets.last,
                          width: 60,
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.inventory_2_outlined),
                        ),
                        title: const Text(
                          'Saatnya restock',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        trailing: const Icon(
                          Icons.arrow_forward_rounded,
                          color: AppColors.teal700,
                        ),
                        onTap: () => _selectCollection('saatnya-restock'),
                      ),
                    ),
                  ],
                ],
              );
            }

            if (isDesktop && cards.length == 3) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < cards.length; i++) ...[
                          if (i > 0) SizedBox(width: gap),
                          Expanded(
                            child: _editorialCard(
                              collection: cards[i].collection,
                              count: cards[i].count,
                              minHeight: 148,
                              heavyScrim: false,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (restock) ...[
                    SizedBox(height: gap),
                    _buildRestockBanner(
                      heavyScrim: false,
                      showWideButton: true,
                    ),
                  ],
                ],
              );
            }

            if (isTablet && cards.length == 3 && restock) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _editorialCard(
                            collection: cards[0].collection,
                            count: cards[0].count,
                            minHeight: 112,
                            heavyScrim: false,
                          ),
                        ),
                        SizedBox(width: gap),
                        Expanded(
                          child: _editorialCard(
                            collection: cards[1].collection,
                            count: cards[1].count,
                            minHeight: 112,
                            heavyScrim: false,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: gap),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _editorialCard(
                            collection: cards[2].collection,
                            count: cards[2].count,
                            minHeight: 112,
                            heavyScrim: false,
                          ),
                        ),
                        SizedBox(width: gap),
                        Expanded(
                          child: _buildRestockBanner(
                            compactCard: true,
                            heavyScrim: false,
                            showWideButton: false,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }

            final heavyScrim = textScale >= 1.35 || constraints.maxWidth < 340;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) SizedBox(height: gap),
                  _editorialCard(
                    collection: cards[i].collection,
                    count: cards[i].count,
                    minHeight: heavyScrim ? 124 : 104,
                    heavyScrim: heavyScrim,
                  ),
                ],
                if (restock) ...[
                  if (cards.isNotEmpty) SizedBox(height: gap),
                  _buildRestockBanner(
                    heavyScrim: heavyScrim,
                    showWideButton: !heavyScrim && constraints.maxWidth >= 520,
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  _EditorialStyle _editorialStyleFor(String id) {
    return switch (id) {
      'seller-essentials' => const _EditorialStyle(
        baseColor: Color(0xFFD9F2E8),
        midColor: Color(0xFFDFF4EC),
        borderColor: Color(0xFFBFE4D6),
        accentColor: AppColors.teal700,
        eyebrow: 'UNTUK SELLER',
        campaignAsset:
            'assets/campaigns/campaign-seller-essentials-512-opt.webp',
        fallbackIcon: Icons.print_outlined,
      ),
      'koleksi-hadiah' => const _EditorialStyle(
        baseColor: Color(0xFFFDF0D5),
        midColor: Color(0xFFFFF4DF),
        borderColor: Color(0xFFF4DCB0),
        accentColor: Color(0xFF9A5B06),
        eyebrow: 'EDISI HADIAH',
        campaignAsset: 'assets/campaigns/campaign-koleksi-hadiah-512-opt.webp',
        fallbackIcon: Icons.redeem_outlined,
      ),
      'bundling-pilihan' => const _EditorialStyle(
        baseColor: Color(0xFFFCE3E8),
        midColor: Color(0xFFFFECEF),
        borderColor: Color(0xFFF4C8D2),
        accentColor: Color(0xFF9F1239),
        eyebrow: 'PAKET HEMAT',
        campaignAsset:
            'assets/campaigns/campaign-bundling-pilihan-512-opt.webp',
        fallbackIcon: Icons.all_inbox_outlined,
      ),
      _ => const _EditorialStyle(
        baseColor: Color(0xFFD9F2E8),
        midColor: Color(0xFFEBF7F2),
        borderColor: Color(0xFFC8E7DC),
        accentColor: AppColors.teal700,
        eyebrow: 'KOLEKSI',
        campaignAsset: null,
        fallbackIcon: Icons.collections_bookmark_outlined,
      ),
    };
  }

  /// Integrated Side-Gradient Editorial Card (Option A):
  /// artwork fills the card smoothly while a horizontal gradient scrim blends
  /// behind the copy area so text and photography read as one unified surface.
  Widget _editorialCard({
    required EditorialCollection collection,
    required int count,
    required double minHeight,
    required bool heavyScrim,
  }) {
    final style = _editorialStyleFor(collection.id);
    final assetPath = _collectionAsset(collection.id);
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      decoration: BoxDecoration(
        color: style.baseColor,
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        border: Border.all(color: style.borderColor, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _selectCollection(collection.id),
            child: Stack(
              children: [
                if (style.campaignAsset != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Image.asset(
                        style.campaignAsset!,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0.75, 0.55),
                        gaplessPlayback: true,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => Align(
                          alignment: Alignment.centerRight,
                          child: Padding(
                            padding: const EdgeInsets.only(
                              right: AppSpacing.md,
                            ),
                            child: _editorialIcon(
                              style.fallbackIcon,
                              assetPath: assetPath,
                              size: 64,
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.md),
                        child: _editorialIcon(
                          style.fallbackIcon,
                          assetPath: assetPath,
                          size: 64,
                        ),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            style.baseColor.withAlpha(heavyScrim ? 250 : 244),
                            style.midColor.withAlpha(heavyScrim ? 236 : 216),
                            style.midColor.withAlpha(heavyScrim ? 120 : 28),
                            style.midColor.withAlpha(0),
                          ],
                          stops: heavyScrim
                              ? const [0, .52, .78, 1]
                              : const [0, .38, .64, .88],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md - 2,
                    AppSpacing.md,
                    AppSpacing.md - 2,
                  ),
                  child: FractionallySizedBox(
                    widthFactor: heavyScrim ? 0.88 : 0.62,
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          style.eyebrow,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: style.accentColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(height: 3),
                        _editorialCopy(collection, count),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                count > 0 ? '$count produk' : 'Lihat koleksi',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: style.accentColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: Colors.white.withAlpha(235),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.navy900.withAlpha(14),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.arrow_forward_rounded,
                                color: style.accentColor,
                                size: 13,
                              ),
                            ),
                          ],
                        ),
                      ],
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

  Widget _editorialIcon(IconData icon, {String? assetPath, double size = 56}) {
    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: assetPath == null
            ? Icon(icon, color: AppColors.teal700, size: size * .62)
            : Image.asset(
                assetPath,
                width: size,
                height: size,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) =>
                    Icon(icon, color: AppColors.teal700, size: size * .62),
              ),
      ),
    );
  }

  Widget _editorialCopy(EditorialCollection collection, int count) {
    return Text(
      collection.title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: AppColors.navy900,
        fontWeight: FontWeight.w900,
        fontSize: 16,
        height: 1.16,
        letterSpacing: -.2,
      ),
    );
  }

  String? _collectionAsset(String id) {
    return switch (id) {
      'seller-essentials' =>
        'assets/category_icons/ic-commerce-seller-tools-128.webp',
      'koleksi-hadiah' => 'assets/category_icons/ic-commerce-gift-128.webp',
      'bundling-pilihan' =>
        'assets/category_icons/ic-commerce-bundles-128.webp',
      _ => null,
    };
  }

  Widget _buildContextBanner() {
    final collection = EditorialCollections.byId(catalog.query.collectionId);
    final title =
        collection?.title ??
        catalog.categories
            .where((category) => category.slug == catalog.query.categorySlug)
            .map((category) => category.name)
            .firstOrNull ??
        'Katalog';
    return Card(
      color: AppColors.infoSurface,
      child: ListTile(
        leading: const Icon(Icons.filter_alt_outlined, color: AppColors.info),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: const Text('Filter aktif'),
        trailing: IconButton(
          tooltip: 'Hapus filter kategori atau koleksi',
          onPressed: () => _selectCollection(null),
          icon: const Icon(Icons.close_rounded),
        ),
      ),
    );
  }

  Widget _buildProductHeader() {
    final count = catalog.total;
    final label = count != null
        ? '$count produk'
        : '${catalog.products.length} produk dimuat';
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          catalog.query.query.trim().isEmpty
              ? 'Produk pilihan'
              : 'Hasil pencarian',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          style: const TextStyle(color: AppColors.slate500, fontSize: 12),
        ),
      ],
    );
    final filterButton = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFD0E3DC)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      onPressed: _openFilters,
      icon: Badge(
        isLabelVisible: catalog.query.hasActiveFilters,
        backgroundColor: AppColors.teal700,
        child: const Icon(Icons.tune_rounded, size: 18),
      ),
      label: const Text('Filter & Urutkan'),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        if (constraints.maxWidth / textScale < 338) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleBlock,
              const SizedBox(height: AppSpacing.sm),
              filterButton,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: titleBlock),
            const SizedBox(width: AppSpacing.sm),
            filterButton,
          ],
        );
      },
    );
  }

  Widget _buildRestockBanner({
    bool compactCard = false,
    bool heavyScrim = false,
    bool showWideButton = false,
  }) {
    const baseColor = Color(0xFFD9F2E8);
    const midColor = Color(0xFFE7F7F0);
    final effectiveWideButton = !compactCard && !heavyScrim && showWideButton;
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'RESTOCK RUTIN',
          style: TextStyle(
            color: AppColors.teal700,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          'Saatnya restock',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.navy900,
            fontWeight: FontWeight.w900,
            fontSize: 16.5,
            height: 1.15,
            letterSpacing: -.2,
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          'Lengkapi kebutuhan packingmu saat diperlukan.',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: UiPalette.textSecondary,
            fontSize: 12.5,
            height: 1.32,
          ),
        ),
        if (!effectiveWideButton) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Flexible(
                child: Text(
                  'Lihat koleksi',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.teal700,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(235),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  color: AppColors.teal700,
                  size: 13,
                ),
              ),
            ],
          ),
        ],
      ],
    );

    return Container(
      constraints: BoxConstraints(minHeight: compactCard ? 112 : 104),
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        border: Border.all(color: const Color(0xFFBFE4D6), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: AppColors.teal700.withAlpha(14),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _selectCollection('saatnya-restock'),
            child: Stack(
              children: [
                if (effectiveWideButton)
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FractionallySizedBox(
                        widthFactor: 0.56,
                        heightFactor: 1,
                        child: IgnorePointer(
                          child: Image.asset(
                            'assets/campaigns/campaign-saatnya-restock-512-opt.webp',
                            fit: BoxFit.cover,
                            alignment: const Alignment(0.3, 0.55),
                            gaplessPlayback: true,
                            excludeFromSemantics: true,
                            errorBuilder: (_, _, _) => const Align(
                              alignment: Alignment.centerRight,
                              child: Padding(
                                padding: EdgeInsets.only(right: AppSpacing.lg),
                                child: Icon(
                                  Icons.inventory_2_rounded,
                                  color: AppColors.teal700,
                                  size: 48,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Image.asset(
                        'assets/campaigns/campaign-saatnya-restock-512-opt.webp',
                        fit: BoxFit.cover,
                        alignment: Alignment(compactCard ? 0.78 : 0.85, 0.55),
                        gaplessPlayback: true,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => const Align(
                          alignment: Alignment.centerRight,
                          child: Padding(
                            padding: EdgeInsets.only(right: AppSpacing.lg),
                            child: Icon(
                              Icons.inventory_2_rounded,
                              color: AppColors.teal700,
                              size: 48,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            baseColor.withAlpha(heavyScrim ? 252 : 248),
                            midColor.withAlpha(heavyScrim ? 242 : 230),
                            midColor.withAlpha(heavyScrim ? 140 : 40),
                            midColor.withAlpha(0),
                          ],
                          stops: heavyScrim
                              ? const [0, .58, .82, 1]
                              : effectiveWideButton
                              ? const [0, .46, .66, .88]
                              : const [0, .50, .74, .96],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.md - 2,
                  ),
                  child: effectiveWideButton
                      ? Row(
                          children: [
                            Expanded(flex: 6, child: copy),
                            const Spacer(flex: 3),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 11,
                                ),
                              ),
                              onPressed: () =>
                                  _selectCollection('saatnya-restock'),
                              icon: const Icon(
                                Icons.arrow_forward_rounded,
                                size: 17,
                              ),
                              label: const Text('Lihat koleksi'),
                            ),
                          ],
                        )
                      : FractionallySizedBox(
                          widthFactor: heavyScrim ? 0.9 : 0.64,
                          alignment: Alignment.centerLeft,
                          child: copy,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProductContent() {
    final products = _showAll || catalog.query.collectionId != null
        ? catalog.products
        : catalog.products.take(6).toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildProductGrid(products),
        if (!_showAll &&
            catalog.query.collectionId == null &&
            catalog.products.length > 6) ...[
          const SizedBox(height: AppSpacing.md),
          Center(
            child: OutlinedButton.icon(
              onPressed: () => setState(() => _showAll = true),
              icon: const Icon(Icons.grid_view_rounded),
              label: const Text('Lihat semua produk'),
            ),
          ),
        ],
        if (catalog.hasMore) ...[
          const SizedBox(height: AppSpacing.md),
          Center(
            child: OutlinedButton(
              onPressed: catalog.isRefreshing ? null : catalog.loadMore,
              child: Text(
                catalog.isRefreshing ? 'Memuat...' : 'Muat lebih banyak',
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildProductGrid(List<Product> products) {
    return LayoutBuilder(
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
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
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
    );
  }

  Widget _buildStaleBanner() {
    return Card(
      color: AppColors.warningSurface,
      child: ListTile(
        dense: true,
        leading: const Icon(
          Icons.sync_problem_outlined,
          color: AppColors.warning,
        ),
        title: Text(catalog.staleErrorMessage!),
        trailing: IconButton(
          tooltip: 'Coba lagi',
          onPressed: () => catalog.load(refresh: true),
          icon: const Icon(Icons.refresh_rounded),
        ),
      ),
    );
  }

  bool _retrying = false;

  Future<void> _retryCatalog() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    try {
      await Future.wait([
        catalog.load(refresh: true),
        Future<void>.delayed(const Duration(milliseconds: 520)),
      ]);
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  Widget _buildErrorState() {
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 260),
      child: _retrying
          ? Column(
              key: const ValueKey('catalog-retrying-state'),
              children: [
                Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.mint,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFA7DAC9)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.teal700,
                        ),
                      ),
                      SizedBox(width: 9),
                      Text(
                        'Menghubungkan ulang ke katalog...',
                        style: TextStyle(
                          color: AppColors.teal700,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const OngkirinProductGridSkeleton(count: 4),
              ],
            )
          : EmptyState(
              key: const ValueKey('catalog-error-state'),
              title: 'Katalog belum dapat dimuat',
              message: catalog.errorMessage!,
              icon: Icons.error_outline_rounded,
              artworkAsset: 'assets/states/state-general-error-512.webp',
              artworkLabel: 'Ilustrasi kendala saat memuat katalog',
              onAction: _retryCatalog,
              actionLabel: 'Coba lagi',
            ),
    );
  }

  Widget _buildEmptyState() {
    final isFiltered = catalog.query != const CatalogQuery();
    final message = isFiltered
        ? 'Tidak ada produk yang cocok. Coba kata kunci lain atau hapus filter.'
        : 'Belum ada produk aktif yang tersedia.';
    return EmptyState(
      title: 'Produk tidak ditemukan',
      message: message,
      icon: Icons.inventory_2_outlined,
      artworkAsset: isFiltered
          ? 'assets/states/state-product-search-empty-512.webp'
          : null,
      artworkLabel: isFiltered ? 'Ilustrasi pencarian produk kosong' : null,
      onAction: isFiltered
          ? () => catalog.load(nextQuery: const CatalogQuery())
          : null,
      actionLabel: 'Lihat semua produk',
    );
  }

  Future<void> _openFilters() async {
    final query = await showModalBottomSheet<CatalogQuery>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.sheet),
        ),
      ),
      builder: (_) => CatalogFilterSheet(
        initialQuery: catalog.query,
        categories: catalog.categories,
        pinnedCategorySlug: catalog.query.categorySlug,
      ),
    );
    if (!mounted || query == null) return;
    catalog.load(nextQuery: query);
  }

  void _selectCategory(String? slug) {
    setState(() => _showAll = true);
    catalog.load(
      nextQuery: catalog.query.copyWith(
        categorySlug: slug,
        categorySlugs: const {},
        collectionId: null,
      ),
    );
  }

  void _selectCollection(String? collectionId) {
    commerce.visits?.openCollection(collectionId);
    setState(() => _showAll = true);
    catalog.load(
      nextQuery: catalog.query.copyWith(
        categorySlug: null,
        categorySlugs: const {},
        collectionId: collectionId,
      ),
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

  Future<void> _openCart() async {
    if (widget.onOpenCart != null) {
      widget.onOpenCart!();
      return;
    }
    if (!commerce.service.isSignedIn) {
      widget.onOpenAccount();
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CartScreen(
          controller: commerce,
          onOpenAccount: widget.onOpenAccount,
        ),
      ),
    );
  }
}

class _EditorialCardData {
  final EditorialCollection collection;
  final int count;

  const _EditorialCardData({required this.collection, required this.count});
}

class _EditorialStyle {
  final Color baseColor;
  final Color midColor;
  final Color borderColor;
  final Color accentColor;
  final String eyebrow;
  final String? campaignAsset;
  final IconData fallbackIcon;

  const _EditorialStyle({
    required this.baseColor,
    required this.midColor,
    required this.borderColor,
    required this.accentColor,
    required this.eyebrow,
    required this.campaignAsset,
    required this.fallbackIcon,
  });
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
