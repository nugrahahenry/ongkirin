import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../core/widgets/ongkirin_skeleton.dart';
import '../../data/models/catalog_query.dart';
import '../../data/models/catalog_page.dart';
import '../../data/models/product.dart';
import '../favorites/favorites_screen.dart';
import '../info/notifications_screen.dart';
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
  final _pendingProductIds = <String>{};
  bool _showAll = false;
  bool _campaignsPrecached = false;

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

  void _syncExternalSearchQuery() {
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
                    tooltip: 'Notifikasi',
                    icon: Icons.notifications_none_rounded,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const NotificationsScreen(),
                      ),
                    ),
                  ),
                  HeaderPillAction(
                    tooltip: 'Favorit',
                    icon: Icons.favorite_border_rounded,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const FavoritesScreen(),
                      ),
                    ),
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
                        _buildHero(),
                        const SizedBox(height: AppSpacing.lg),
                        _buildCategoryStrip(),
                        const SizedBox(height: AppSpacing.lg),
                        _buildEditorialCollections(),
                        const SizedBox(height: AppSpacing.md),
                        _buildRestockBanner(),
                        if (catalog.query.collectionId != null ||
                            catalog.query.categorySlug != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          _buildContextBanner(),
                        ],
                        const SizedBox(height: AppSpacing.xl),
                        _buildProductHeader(),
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
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFD8F2E8), Color(0xFFF3FAF7), Color(0xFFFFF8EC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        border: Border.all(color: const Color(0xFFC8E7DC)),
        boxShadow: [
          BoxShadow(
            color: AppColors.teal700.withAlpha(18),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: .34,
                  child: Image.asset(
                    'assets/brand/motifs/brand-bg-editorial-journey-warm.png',
                    fit: BoxFit.cover,
                    alignment: Alignment.bottomRight,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xE8D8F2E8),
                      Color(0xB8EAF6F0),
                      Color(0x10FFF8EC),
                    ],
                    stops: [0, .48, .85],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final copy = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Bikin setiap paket lebih berarti',
                        style: TextStyle(
                          color: AppColors.navy900,
                          fontSize: 23,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          fontStyle: FontStyle.italic,
                          letterSpacing: -.4,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs + 2),
                      const Text(
                        'Perlengkapan packing, jualan, dan hadiah dalam satu tempat.',
                        style: TextStyle(
                          color: AppColors.navy900,
                          height: 1.38,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton.icon(
                        onPressed: () => _selectCollection(null),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                        label: const Text('Jelajahi koleksi'),
                      ),
                    ],
                  );
                  if (constraints.maxWidth >= 352) {
                    return Row(
                      children: [
                        Expanded(child: copy),
                        const SizedBox(width: AppSpacing.md),
                        OngkirinParcelIllustration(
                          compact: constraints.maxWidth < 600,
                        ),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      copy,
                      const Align(
                        alignment: Alignment.centerRight,
                        child: OngkirinParcelIllustration(compact: true),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onChanged: catalog.scheduleSearch,
      onSubmitted: catalog.submitSearch,
      decoration: InputDecoration(
        labelText: 'Cari produk',
        hintText: 'Cari perlengkapan packing, kemasan, atau hadiah…',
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
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _categoryTile(
                  label: 'Semua',
                  slug: '',
                  assetPath: null,
                  icon: Icons.grid_view_rounded,
                  selected:
                      catalog.query.categorySlug == null &&
                      catalog.query.collectionId == null,
                  onTap: () => _selectCategory(null),
                ),
                ...categories.map(
                  (category) => _categoryTile(
                    label: category.label,
                    slug: category.slug,
                    assetPath: ongkirinCategoryAsset(category.slug),
                    icon: category.icon,
                    selected: catalog.query.categorySlug == category.slug,
                    onTap: () => _selectCategory(category.slug),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _categoryTile({
    required String label,
    required String slug,
    required String? assetPath,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final gradient = ongkirinCategoryGradient(slug);
    final accent = ongkirinCategoryAccent(slug);
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: SizedBox(
          width: 82,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(
                color: selected
                    ? AppColors.teal700
                    : Colors.white.withAlpha(220),
                width: selected ? 2 : 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: selected
                      ? AppColors.teal700.withAlpha(42)
                      : AppColors.navy900.withAlpha(8),
                  blurRadius: selected ? 10 : 6,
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: AppSpacing.sm,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(
                          child: assetPath == null
                              ? Icon(icon, size: 28, color: accent)
                              : Image.asset(
                                  assetPath,
                                  width: 46,
                                  height: 46,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) =>
                                      Icon(icon, size: 28, color: accent),
                                ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: selected
                              ? AppColors.teal700
                              : AppColors.navy900,
                          fontSize: 11.5,
                          fontWeight: selected
                              ? FontWeight.w800
                              : FontWeight.w700,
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
      ),
    );
  }

  Widget _buildEditorialCollections() {
    final collections =
        (catalog.visibleCollections.isEmpty
                ? EditorialCollections.all
                : catalog.visibleCollections)
            .where((collection) => collection.id != 'saatnya-restock')
            .take(3)
            .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pilihan untuk kebutuhanmu',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final gap = AppSpacing.sm;
            final cards = collections
                .asMap()
                .entries
                .map((entry) {
                  final collection = entry.value;
                  final count = catalog
                      .collectionProducts(collection.id)
                      .length;
                  final colors = [
                    AppColors.mint,
                    const Color(0xFFFFF2DF),
                    const Color(0xFFFFEDEF),
                  ];
                  return _EditorialCardData(
                    collection: collection,
                    count: count,
                    color: colors[entry.key % colors.length],
                  );
                })
                .toList(growable: false);
            if (constraints.maxWidth >= 600) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final card in cards)
                        Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.sm),
                          child: SizedBox(
                            width: 240,
                            child: _editorialCard(
                              collection: card.collection,
                              count: card.count,
                              color: card.color,
                              compact: true,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final columns = textScale >= 1.35 || constraints.maxWidth < 312
                ? 1
                : textScale >= 1.2 || constraints.maxWidth < 352
                ? 2
                : 3;
            if (columns == 3 && cards.length == 3) {
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) SizedBox(width: gap),
                      Expanded(
                        child: _editorialCard(
                          collection: cards[i].collection,
                          count: cards[i].count,
                          color: cards[i].color,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }
            final cardWidth =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final card in cards)
                  SizedBox(
                    width: cardWidth,
                    child: _editorialCard(
                      collection: card.collection,
                      count: card.count,
                      color: card.color,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _editorialCard({
    required EditorialCollection collection,
    required int count,
    required Color color,
    bool compact = false,
  }) {
    final icon = switch (collection.id) {
      'seller-essentials' => Icons.print_outlined,
      'koleksi-hadiah' => Icons.redeem_outlined,
      'bundling-pilihan' => Icons.all_inbox_outlined,
      _ => Icons.collections_bookmark_outlined,
    };
    final gradient = switch (collection.id) {
      'seller-essentials' => const LinearGradient(
        colors: [Color(0xFFE3F5EE), Color(0xFFC9EBDF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      'koleksi-hadiah' => const LinearGradient(
        colors: [Color(0xFFFFF3DC), Color(0xFFFEE2B8)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      'bundling-pilihan' => const LinearGradient(
        colors: [Color(0xFFFFECEF), Color(0xFFFFD6DF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      _ => LinearGradient(colors: [color, color]),
    };
    final campaignAsset = switch (collection.id) {
      'seller-essentials' =>
        'assets/campaigns/campaign-seller-essentials-512-opt.webp',
      'koleksi-hadiah' =>
        'assets/campaigns/campaign-koleksi-hadiah-512-opt.webp',
      'bundling-pilihan' =>
        'assets/campaigns/campaign-bundling-pilihan-512-opt.webp',
      _ => null,
    };
    final assetPath = _collectionAsset(collection.id);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: Colors.white.withAlpha(220), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(10),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _selectCollection(collection.id),
            child: compact
                ? Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm + 2),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: 84,
                            height: 64,
                            child: campaignAsset != null
                                ? Image.asset(
                                    campaignAsset,
                                    fit: BoxFit.cover,
                                    alignment: Alignment.bottomCenter,
                                    gaplessPlayback: true,
                                    errorBuilder: (_, _, _) => _editorialIcon(
                                      icon,
                                      assetPath: assetPath,
                                      size: 52,
                                    ),
                                  )
                                : _editorialIcon(
                                    icon,
                                    assetPath: assetPath,
                                    size: 52,
                                  ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm + 2),
                        Expanded(child: _editorialCopy(collection, count)),
                        const SizedBox(width: AppSpacing.xs),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.teal700,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (campaignAsset != null)
                        AspectRatio(
                          aspectRatio: 4 / 3,
                          child: Image.asset(
                            campaignAsset,
                            fit: BoxFit.cover,
                            alignment: Alignment.bottomCenter,
                            gaplessPlayback: true,
                            errorBuilder: (_, _, _) => Center(
                              child: _editorialIcon(
                                icon,
                                assetPath: assetPath,
                                size: 56,
                              ),
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.md),
                          child: Center(
                            child: _editorialIcon(
                              icon,
                              assetPath: assetPath,
                              size: 56,
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.sm + 2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _editorialCopy(collection, count),
                            const SizedBox(height: AppSpacing.sm),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.arrow_forward_rounded,
                                  color: AppColors.teal700,
                                  size: 15,
                                ),
                              ),
                            ),
                          ],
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          collection.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
        ),
        const SizedBox(height: 4),
        Text(
          count > 0 ? '$count produk' : 'Lihat koleksi',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.slate500, fontSize: 12),
        ),
      ],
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
        subtitle: const Text('Konteks aktif di katalog'),
        trailing: IconButton(
          tooltip: 'Hapus konteks',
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
        if (constraints.maxWidth < 360 || textScale >= 1.35) {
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

  Widget _buildRestockBanner() {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE0F4EC), Color(0xFFF2FAF7)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFC8E7DC)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        child: InkWell(
          onTap: () => _selectCollection('saatnya-restock'),
          borderRadius: BorderRadius.circular(AppRadii.card + 2),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md + 2),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final textScale =
                    MediaQuery.textScalerOf(context).scale(14) / 14;
                final narrow = constraints.maxWidth < 360 || textScale >= 1.35;
                final content = Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 72,
                        height: 54,
                        child: Image.asset(
                          'assets/campaigns/campaign-saatnya-restock-512-opt.webp',
                          fit: BoxFit.cover,
                          alignment: Alignment.bottomCenter,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(
                              Icons.inventory_2_rounded,
                              color: AppColors.teal700,
                              size: 36,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Saatnya restock',
                            style: TextStyle(
                              color: AppColors.navy900,
                              fontWeight: FontWeight.w800,
                              fontSize: 16.5,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Lengkapi kebutuhan packingmu saat diperlukan.',
                            style: TextStyle(
                              color: AppColors.slate500,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!narrow) ...[
                      const SizedBox(width: AppSpacing.sm),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        onPressed: () => _selectCollection('saatnya-restock'),
                        child: const Text('Lihat koleksi'),
                      ),
                    ],
                  ],
                );
                if (!narrow) return content;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    content,
                    const SizedBox(height: AppSpacing.sm),
                    FilledButton(
                      onPressed: () => _selectCollection('saatnya-restock'),
                      child: const Text('Lihat koleksi'),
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

  Widget _buildErrorState() {
    return EmptyState(
      title: 'Katalog belum dapat dimuat',
      message: catalog.errorMessage!,
      icon: Icons.error_outline_rounded,
      artworkAsset: 'assets/states/state-general-error-512.webp',
      artworkLabel: 'Ilustrasi kendala saat memuat katalog',
      onAction: () => catalog.load(refresh: true),
      actionLabel: 'Coba lagi',
    );
  }

  Widget _buildEmptyState() {
    final isFiltered =
        catalog.query.query.trim().isNotEmpty || catalog.query.hasActiveFilters;
    final message = catalog.query.query.trim().isEmpty
        ? 'Belum ada produk aktif yang tersedia.'
        : 'Tidak ada produk yang cocok dengan pencarian dan filter ini.';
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
      actionLabel: 'Bersihkan pencarian',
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
  final Color color;

  const _EditorialCardData({
    required this.collection,
    required this.count,
    required this.color,
  });
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
