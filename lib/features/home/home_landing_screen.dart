import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../data/models/catalog_page.dart';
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
  final VoidCallback? onOpenCalculator;
  final VoidCallback? onOpenCart;

  const HomeLandingScreen({
    super.key,
    required this.catalogController,
    required this.commerceController,
    required this.onOpenCommerce,
    required this.onOpenAccount,
    required this.onOpenProduct,
    this.onOpenCalculator,
    this.onOpenCart,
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
                titleWidget: const OngkirinBrandMark(),
                light: true,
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
                    onPressed:
                        widget.onOpenCart ?? () => widget.onOpenCommerce(null),
                    icon: Badge(
                      isLabelVisible: commerce.cart.itemCount > 0,
                      label: Text('${commerce.cart.itemCount}'),
                      child: const Icon(Icons.shopping_bag_outlined),
                    ),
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
                    _buildSearchPrompt(),
                    const SizedBox(height: AppSpacing.xl),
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

  Widget _buildSearchPrompt() {
    return Semantics(
      button: true,
      label: 'Cari perlengkapan kirim atau hadiah',
      child: InkWell(
        onTap: () => widget.onOpenCommerce(null),
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.slate200),
            boxShadow: [
              BoxShadow(
                color: AppColors.navy900.withAlpha(10),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Row(
            children: [
              Icon(Icons.search_rounded, color: AppColors.navy900, size: 28),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  'Cari perlengkapan kirim atau hadiah...',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.slate500,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHero() {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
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
          final wide = constraints.maxWidth >= 520;
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kemas. Kirim. Tenang.',
                style: TextStyle(
                  color: AppColors.navy900,
                  fontSize: 24,
                  height: 1.12,
                  fontWeight: FontWeight.w700,
                  fontStyle: FontStyle.italic,
                  letterSpacing: -.5,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'Semua kebutuhan paketmu dalam satu aplikasi.',
                style: TextStyle(
                  color: AppColors.navy900,
                  height: 1.4,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: () => widget.onOpenCommerce(null),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Jelajahi sekarang'),
              ),
            ],
          );
          if (wide) {
            return Row(
              children: [
                Expanded(child: copy),
                const SizedBox(width: AppSpacing.md),
                const OngkirinParcelIllustration(),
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

  Widget _buildQuickActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Aksi cepat',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final gap = AppSpacing.sm;
            final columns = constraints.maxWidth >= 330 ? 3 : 1;
            final width = columns == 1
                ? constraints.maxWidth
                : (constraints.maxWidth - gap * 2) / 3;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                SizedBox(
                  width: width,
                  child: _quickAction(
                    Icons.route_rounded,
                    'Cek Ongkir',
                    'Bandingkan biaya kirim',
                    onTap: widget.onOpenCalculator,
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _quickAction(
                    Icons.inventory_2_outlined,
                    'Asisten Packing',
                    'Temukan kemasan yang pas',
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _quickAction(
                    Icons.store_mall_directory_outlined,
                    'Lokasi Toko',
                    'Cek toko terdekat',
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _quickAction(
    IconData icon,
    String title,
    String subtitle, {
    VoidCallback? onTap,
  }) {
    final enabled = onTap != null;
    return Semantics(
      button: enabled,
      label: enabled ? '$title. $subtitle' : '$title. Belum tersedia',
      child: Card(
        color: Colors.white.withAlpha(210),
        child: InkWell(
          onTap: onTap ?? () => _showUnavailable(title),
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: AppColors.teal700, size: 28),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  enabled ? subtitle : 'Segera hadir',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.slate500,
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategories() {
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Jelajahi kategori',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: () => widget.onOpenCommerce(null),
              child: const Text('Lihat semua'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 360 ? 4 : 2;
            final gap = AppSpacing.sm;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: categories
                  .take(8)
                  .map(
                    (category) => SizedBox(
                      width: width,
                      child: _categoryTile(
                        name: category.label,
                        icon: category.icon,
                        tint: category.tint,
                        onTap: () => widget.onOpenCommerce(category.slug),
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

  Widget _categoryTile({
    required String name,
    required IconData icon,
    required Color tint,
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
              Container(
                width: 48,
                height: 40,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: AppColors.teal700),
              ),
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
        const SizedBox(height: AppSpacing.md),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: collections.asMap().entries.map((entry) {
              final colors = [
                AppColors.mint,
                const Color(0xFFFFF2DF),
                const Color(0xFFFFEDEF),
              ];
              final color = colors[entry.key % colors.length];
              final collection = entry.value;
              return Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: SizedBox(
                  width: 236,
                  child: Card(
                    color: color,
                    child: InkWell(
                      onTap: () => widget.onOpenCommerce(collection.id),
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                collection.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: AppColors.teal700,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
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

  void _showUnavailable(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$feature belum tersedia di demo ini.')),
    );
  }
}
