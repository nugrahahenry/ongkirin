import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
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
  final _pendingProductIds = <String>{};
  bool _showAll = false;

  CatalogController get catalog => widget.catalogController;
  CommerceController get commerce => widget.commerceController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: catalog.query.query);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) catalog.initialize();
    });
  }

  @override
  void dispose() {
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
            return Scaffold(
              appBar: OngkirinHeader(
                title: 'Toko',
                titleWidget: const OngkirinBrandMark(),
                light: true,
                backgroundAsset:
                    'assets/brand/motifs/brand-bg-header-wave-mint.png',
                actions: [
                  IconButton(
                    tooltip: 'Notifikasi',
                    onPressed: () => _showUnavailable('Notifikasi'),
                    icon: const Icon(Icons.notifications_none_rounded),
                  ),
                  IconButton(
                    tooltip: 'Favorit',
                    onPressed: widget.onOpenAccount,
                    icon: const Icon(Icons.favorite_border_rounded),
                  ),
                  IconButton(
                    tooltip: 'Keranjang',
                    onPressed: _openCart,
                    icon: Badge(
                      isLabelVisible: commerce.cart.itemCount > 0,
                      label: Text('${commerce.cart.itemCount}'),
                      child: const Icon(Icons.shopping_bag_outlined),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
              ),
              body: RefreshIndicator(
                onRefresh: () => catalog.load(refresh: true),
                child: ListView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.lg,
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
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 56),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (catalog.products.isEmpty)
                      _buildEmptyState()
                    else
                      _buildProductContent(),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildHero() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.mint, Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.slate200),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Bikin setiap paket lebih berarti',
                style: TextStyle(
                  color: AppColors.navy900,
                  fontSize: 24,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                  fontStyle: FontStyle.italic,
                  letterSpacing: -.4,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'Perlengkapan packing, jualan, dan hadiah dalam satu tempat.',
                style: TextStyle(color: AppColors.navy900, height: 1.4),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: () => _selectCollection(null),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Jelajahi koleksi'),
              ),
            ],
          );
          if (constraints.maxWidth >= 352) {
            return Row(
              children: [
                Expanded(child: copy),
                const SizedBox(width: AppSpacing.md),
                OngkirinParcelIllustration(compact: constraints.maxWidth < 600),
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
      return const SizedBox(
        height: 48,
        child: Center(child: LinearProgressIndicator()),
      );
    }
    final categories = catalog.categories.isEmpty
        ? ongkirinDefaultCategoryShortcuts
        : catalog.categories
              .map(
                (category) => OngkirinCategoryShortcut(
                  label: category.name,
                  slug: category.slug,
                  icon: _categoryIcon(category.slug),
                  tint: AppColors.mint,
                ),
              )
              .toList(growable: false);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _categoryChip(
            label: 'Semua',
            assetPath: null,
            icon: Icons.grid_view_rounded,
            selected:
                catalog.query.categorySlug == null &&
                catalog.query.collectionId == null,
            onSelected: (_) => _selectCategory(null),
          ),
          ...categories.map(
            (category) => _categoryChip(
              label: category.label,
              assetPath: _categoryAsset(category.slug),
              icon: category.icon,
              selected: catalog.query.categorySlug == category.slug,
              onSelected: (_) => _selectCategory(category.slug),
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryChip({
    required String label,
    required String? assetPath,
    required IconData icon,
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: FilterChip(
        avatar: assetPath == null
            ? Icon(icon, size: 18)
            : Image.asset(
                assetPath,
                width: 24,
                height: 24,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Icon(icon, size: 18),
              ),
        label: Text(label),
        selected: selected,
        onSelected: onSelected,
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
                child: Row(
                  children: [
                    for (final card in cards)
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: SizedBox(
                          width: 220,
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
              );
            }
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final columns = textScale >= 1.35 || constraints.maxWidth < 312
                ? 1
                : textScale >= 1.2 || constraints.maxWidth < 352
                ? 2
                : 3;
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
    final assetPath = _collectionAsset(collection.id);
    return Card(
      color: color,
      child: InkWell(
        onTap: () => _selectCollection(collection.id),
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: compact
              ? Row(
                  children: [
                    _editorialIcon(icon, assetPath: assetPath, size: 40),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: _editorialCopy(collection, count)),
                    const SizedBox(width: AppSpacing.xs),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      color: AppColors.teal700,
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _editorialIcon(icon, assetPath: assetPath),
                    const SizedBox(height: AppSpacing.sm),
                    _editorialCopy(collection, count),
                    const SizedBox(height: AppSpacing.sm),
                    const Align(
                      alignment: Alignment.centerRight,
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        color: AppColors.teal700,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _editorialIcon(IconData icon, {String? assetPath, double size = 48}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(190),
        borderRadius: BorderRadius.circular(AppRadii.input),
      ),
      alignment: Alignment.center,
      child: assetPath == null
          ? Icon(icon, color: AppColors.teal700, size: size * .54)
          : Image.asset(
              assetPath,
              width: size * .78,
              height: size * .78,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) =>
                  Icon(icon, color: AppColors.teal700, size: size * .54),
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            catalog.query.query.trim().isEmpty
                ? 'Produk pilihan'
                : 'Hasil pencarian',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: AppColors.slate500, fontSize: 12),
        ),
        const SizedBox(width: AppSpacing.sm),
        IconButton(
          tooltip: 'Filter dan urutkan',
          onPressed: _openFilters,
          icon: Badge(
            isLabelVisible: catalog.query.hasActiveFilters,
            child: const Icon(Icons.tune_rounded),
          ),
        ),
      ],
    );
  }

  Widget _buildRestockBanner() {
    return Card(
      color: AppColors.mint,
      child: InkWell(
        onTap: () => _selectCollection('saatnya-restock'),
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              const Icon(
                Icons.inventory_2_rounded,
                color: AppColors.teal700,
                size: 32,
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
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Lengkapi kebutuhan packingmu saat diperlukan.',
                      style: TextStyle(color: AppColors.slate500),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, color: AppColors.teal700),
            ],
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
      onAction: () => catalog.load(refresh: true),
      actionLabel: 'Coba lagi',
    );
  }

  Widget _buildEmptyState() {
    final message = catalog.query.query.trim().isEmpty
        ? 'Belum ada produk aktif yang tersedia.'
        : 'Tidak ada produk yang cocok dengan pencarian dan filter ini.';
    return EmptyState(
      title: 'Produk tidak ditemukan',
      message: message,
      icon: Icons.inventory_2_outlined,
      onAction: catalog.query.hasActiveFilters || catalog.query.query.isNotEmpty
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

  IconData _categoryIcon(String slug) {
    switch (slug) {
      case 'kemasan':
        return Icons.inventory_2_outlined;
      case 'pelindung':
        return Icons.shield_outlined;
      case 'perekat':
        return Icons.link_rounded;
      case 'alat-seller':
        return Icons.print_outlined;
      case 'label-branding':
        return Icons.sell_outlined;
      case 'gift-hampers':
        return Icons.redeem_outlined;
      case 'paket-bundling':
        return Icons.all_inbox_outlined;
      default:
        return Icons.category_outlined;
    }
  }

  String? _categoryAsset(String slug) {
    final normalized = slug.trim().toLowerCase().replaceAll('_', '-');
    return switch (normalized) {
      'kemasan' => 'assets/category_icons/ic-commerce-packaging-128.webp',
      'pelindung' => 'assets/category_icons/ic-commerce-protection-128.webp',
      'perekat' => 'assets/category_icons/ic-commerce-adhesives-128.webp',
      'alat-seller' || 'alat seller' =>
        'assets/category_icons/ic-commerce-seller-tools-128.webp',
      'branding' ||
      'label-branding' => 'assets/category_icons/ic-commerce-branding-128.webp',
      'hadiah' ||
      'gift-hampers' => 'assets/category_icons/ic-commerce-gift-128.webp',
      'bundling' ||
      'paket-bundling' => 'assets/category_icons/ic-commerce-bundles-128.webp',
      _ => null,
    };
  }

  void _showUnavailable(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$feature belum tersedia di demo ini.')),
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
