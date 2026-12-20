import 'package:flutter/material.dart';

import '../../core/formatting/formatters.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../data/models/catalog_query.dart';
import '../../data/models/catalog_page.dart';
import '../../data/models/product.dart';
import '../commerce/commerce_controller.dart';
import 'catalog_controller.dart';
import 'catalog_filter_sheet.dart';
import 'catalog_product_card.dart';

class CatalogScreen extends StatefulWidget {
  final CatalogController catalogController;
  final CommerceController commerceController;
  final VoidCallback onOpenAccount;

  const CatalogScreen({
    super.key,
    required this.catalogController,
    required this.commerceController,
    required this.onOpenAccount,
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
    catalog.initialize();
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
                light: true,
                actions: [
                  IconButton(
                    tooltip: 'Keranjang',
                    onPressed: _openCart,
                    icon: Badge(
                      isLabelVisible: commerce.cart.itemCount > 0,
                      label: Text('${commerce.cart.itemCount}'),
                      child: const Icon(Icons.shopping_bag_outlined),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Akun Ongkirin',
                    onPressed: widget.onOpenAccount,
                    icon: const Icon(Icons.account_circle_outlined),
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
                    _buildHero(),
                    const SizedBox(height: AppSpacing.lg),
                    _buildSearchField(),
                    const SizedBox(height: AppSpacing.md),
                    _buildCategoryStrip(),
                    const SizedBox(height: AppSpacing.lg),
                    _buildEditorialCollections(),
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
                    if (catalog.errorMessage != null && catalog.products.isEmpty)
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
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.mint, Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.inventory_2_outlined, color: AppColors.teal700, size: 32),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Bikin setiap paket lebih berarti',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 24,
              height: 1.25,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Perlengkapan pengiriman yang bisa kamu pilih sesuai kebutuhan.',
            style: TextStyle(color: AppColors.slate500, height: 1.45),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            onPressed: () => _selectCollection(null),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: const Text('Jelajahi koleksi'),
          ),
        ],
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
        hintText: 'Cari berdasarkan nama atau SKU',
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
    if (catalog.categories.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _categoryChip(
            label: 'Semua',
            selected: catalog.query.categorySlug == null &&
                catalog.query.collectionId == null,
            onSelected: (_) => _selectCategory(null),
          ),
          ...catalog.categories.map(
            (category) => _categoryChip(
              label: category.name,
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
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        onSelected: onSelected,
      ),
    );
  }

  Widget _buildEditorialCollections() {
    final collections = catalog.visibleCollections;
    if (collections.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pilihan untuk kebutuhanmu',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: collections.map((collection) {
              final count = catalog.collectionProducts(collection.id).length;
              return Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: ActionChip(
                  avatar: const Icon(Icons.auto_awesome_outlined, size: 18),
                  label: Text(collection.title),
                  tooltip: '$count produk tersedia',
                  onPressed: () => _selectCollection(collection.id),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildContextBanner() {
    final collection = EditorialCollections.byId(catalog.query.collectionId);
    final title = collection?.title ??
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
            catalog.query.query.trim().isEmpty ? 'Produk pilihan' : 'Hasil pencarian',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
        Text(label, style: const TextStyle(color: AppColors.slate500, fontSize: 12)),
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

  Widget _buildProductContent() {
    final products = _showAll || catalog.query.collectionId != null
        ? catalog.products
        : catalog.products.take(6).toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildProductGrid(products),
        if (!_showAll && catalog.query.collectionId == null && catalog.products.length > 6) ...[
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
              child: Text(catalog.isRefreshing ? 'Memuat...' : 'Muat lebih banyak'),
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
        final columns = constraints.maxWidth < 360 || textScale >= 1.7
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
        leading: const Icon(Icons.sync_problem_outlined, color: AppColors.warning),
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openCart() async {
    if (!commerce.service.isSignedIn) {
      widget.onOpenAccount();
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AnimatedBuilder(
        animation: commerce,
        builder: (context, _) {
          final cart = commerce.cart;
          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              children: [
                Text('Keranjang', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                if (cart.isEmpty)
                  const EmptyState(
                    title: 'Keranjang masih kosong',
                    message: 'Produk yang kamu tambahkan akan tampil di sini.',
                    icon: Icons.shopping_bag_outlined,
                  )
                else ...[
                  ...commerce.cartItems.map(
                    (item) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(item.product?.name ?? 'Produk'),
                      subtitle: Text(OngkirinFormatters.idr(item.lineTotal)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Kurangi jumlah',
                            onPressed: commerce.isLoading
                                ? null
                                : () => commerce.updateCartQuantity(
                                      cartItemId: item.id,
                                      quantity: item.quantity - 1,
                                    ),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Text('${item.quantity}'),
                          IconButton(
                            tooltip: 'Tambah jumlah',
                            onPressed: commerce.isLoading
                                ? null
                                : () => commerce.updateCartQuantity(
                                      cartItemId: item.id,
                                      quantity: item.quantity + 1,
                                    ),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                          IconButton(
                            tooltip: 'Hapus produk',
                            onPressed: commerce.isLoading
                                ? null
                                : () => commerce.removeFromCart(item.id),
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(),
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Subtotal', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      Text(
                        OngkirinFormatters.idr(cart.subtotal),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  if (cart.hasUnavailableItems) ...[
                    const SizedBox(height: AppSpacing.sm),
                    const Text(
                      'Ada produk yang stoknya berubah. Checkout belum tersedia di phase ini.',
                      style: TextStyle(color: AppColors.warning, fontSize: 12),
                    ),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
