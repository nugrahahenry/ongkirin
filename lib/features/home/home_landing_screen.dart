import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../data/models/product.dart';
import '../catalog/catalog_controller.dart';
import '../catalog/catalog_product_card.dart';
import '../commerce/commerce_controller.dart';

class HomeLandingScreen extends StatefulWidget {
  final CatalogController catalogController;
  final CommerceController commerceController;
  final ValueChanged<String?> onOpenCommerce;
  final VoidCallback onOpenAccount;
  final ValueChanged<Product> onOpenProduct;

  const HomeLandingScreen({
    super.key,
    required this.catalogController,
    required this.commerceController,
    required this.onOpenCommerce,
    required this.onOpenAccount,
    required this.onOpenProduct,
  });

  @override
  State<HomeLandingScreen> createState() => _HomeLandingScreenState();
}

class _HomeLandingScreenState extends State<HomeLandingScreen> {
  final _pendingProductIds = <String>{};

  CatalogController get catalog => widget.catalogController;
  CommerceController get commerce => widget.commerceController;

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
                title: 'Ongkirin',
                light: true,
                actions: [
                  IconButton(
                    tooltip: 'Keranjang',
                    onPressed: () => widget.onOpenCommerce(null),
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
              body: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.lg,
                    120,
                  ),
                  children: [
                    _buildHero(),
                    const SizedBox(height: AppSpacing.xl),
                    _buildQuickActions(),
                    const SizedBox(height: AppSpacing.xl),
                    _buildCategories(),
                    const SizedBox(height: AppSpacing.xl),
                    _buildCollections(),
                    const SizedBox(height: AppSpacing.xl),
                    _buildFeaturedProducts(),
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
          const Text(
            'Ongkirin',
            style: TextStyle(
              color: AppColors.teal700,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Kemas. Kirim. Tenang.',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 28,
              height: 1.2,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Siapkan kebutuhan pengiriman dan cek ongkir dari satu tempat.',
            style: TextStyle(color: AppColors.slate500, height: 1.45),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            onPressed: () => widget.onOpenCommerce(null),
            icon: const Icon(Icons.storefront_outlined),
            label: const Text('Jelajahi sekarang'),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Aksi cepat',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _unavailableAction(
                Icons.inventory_2_outlined,
                'Asisten Packing',
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _unavailableAction(
                Icons.store_mall_directory_outlined,
                'Lokasi Toko',
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Cek Ongkir tersedia dari tombol aksi di tengah navigasi.',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.slate500),
        ),
      ],
    );
  }

  Widget _unavailableAction(IconData icon, String label) {
    return Semantics(
      button: true,
      label: '$label. Belum tersedia',
      child: Card(
        color: AppColors.slate50,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              Icon(icon, color: AppColors.slate500),
              const SizedBox(height: AppSpacing.sm),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Belum tersedia',
                style: TextStyle(color: AppColors.slate500, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategories() {
    if (catalog.categories.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Kategori kebutuhan',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 360 ? 4 : 2;
            final gap = AppSpacing.sm;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            final tiles = [...catalog.categories];
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                SizedBox(
                  width: width,
                  child: _categoryTile(
                    name: 'Semua',
                    icon: Icons.grid_view_rounded,
                    onTap: () => widget.onOpenCommerce(null),
                  ),
                ),
                ...tiles.map(
                  (category) => SizedBox(
                    width: width,
                    child: _categoryTile(
                      name: category.name,
                      icon: _categoryIcon(category.slug),
                      onTap: () => widget.onOpenCommerce(category.slug),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _categoryTile({
    required String name,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Column(
            children: [
              Icon(icon, color: AppColors.teal700),
              const SizedBox(height: AppSpacing.sm),
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCollections() {
    final collections = catalog.visibleCollections
        .where((collection) => collection.id != 'saatnya-restock')
        .toList(growable: false);
    if (collections.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Koleksi pilihan',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.md),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: collections.map((collection) {
              return Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: ActionChip(
                  avatar: const Icon(Icons.auto_awesome_outlined, size: 18),
                  label: Text(collection.title),
                  onPressed: () => widget.onOpenCommerce(collection.id),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildFeaturedProducts() {
    final products = catalog
        .collectionProducts('produk-unggulan')
        .take(6)
        .toList(growable: false);
    if (products.isEmpty) {
      if (catalog.isLoading) {
        return const Center(child: CircularProgressIndicator());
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
            const Expanded(
              child: Text(
                'Produk unggulan',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: () => widget.onOpenCommerce(null),
              child: const Text('Lihat semua'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth < 360 ? 1 : 2;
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
