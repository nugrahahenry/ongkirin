import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/ui_palette.dart';
import '../../core/widgets/ongkirin_components.dart';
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
  static const _heroBackground =
      'assets/hero/hero-home-journey-landscape-1024.webp';
  static const _heroForeground =
      'assets/hero/hero-home-signature-hug-foreground-512.webp';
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
                    96,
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final stackVertically = constraints.maxWidth < 340 || textScale >= 1.3;
        final minHeight = constraints.maxWidth >= 600 ? 228.0 : 196.0;
        final copy = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Kemas. Kirim. Tenang.',
              style: TextStyle(
                color: AppColors.navy900,
                fontSize: 23,
                height: 1.14,
                fontWeight: FontWeight.w700,
                fontStyle: FontStyle.italic,
                letterSpacing: -.5,
              ),
            ),
            const SizedBox(height: AppSpacing.xs + 2),
            const Text(
              'Semua kebutuhan paketmu dalam satu aplikasi.',
              style: TextStyle(
                color: AppColors.navy900,
                height: 1.32,
                fontSize: 13.5,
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
                  'Jelajahi sekarang',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        );

        return ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: Container(
            constraints: BoxConstraints(minHeight: minHeight),
            decoration: BoxDecoration(
              color: AppColors.mint,
              border: Border.all(color: AppColors.slate200),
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
                          Color(0xF5F0FAF7),
                          Color(0xE8F0FAF7),
                          Color(0x14F0FAF7),
                        ],
                        stops: [0, .52, .78],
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
                    right: constraints.maxWidth >= 600 ? 12 : -4,
                    top: 4,
                    bottom: 0,
                    width: constraints.maxWidth >= 600
                        ? minHeight * 1.18
                        : minHeight * 1.05,
                    child: AssetArtwork(
                      assetPath: _heroForeground,
                      decorative: true,
                      fit: BoxFit.contain,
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
        );
      },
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
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final gap = AppSpacing.sm;
            final columns = constraints.maxWidth >= 336 && textScale < 1.5
                ? 2
                : 1;
            final cards = [
              _quickAction(
                Icons.inventory_2_outlined,
                'Asisten Packing',
                'Temukan kemasan yang pas',
              ),
              _quickAction(
                Icons.store_mall_directory_outlined,
                'Lokasi Toko',
                'Cek toko terdekat',
              ),
            ];
            if (columns == 1) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  cards[0],
                  SizedBox(height: gap),
                  cards[1],
                ],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[0]),
                  SizedBox(width: gap),
                  Expanded(child: cards[1]),
                ],
              ),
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
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.mint,
                    borderRadius: BorderRadius.circular(AppRadii.input),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, color: AppColors.teal700, size: 24),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                const SizedBox(width: AppSpacing.xs),
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: AppColors.teal700,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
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
                                  icon: rowItems[j].icon,
                                  tint: rowItems[j].tint,
                                  assetPath: _categoryAsset(rowItems[j].slug),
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
    required IconData icon,
    required Color tint,
    String? assetPath,
    required VoidCallback onTap,
  }) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.sm,
            horizontal: AppSpacing.xs,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 72,
                height: 48,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: assetPath == null
                    ? Icon(icon, color: AppColors.teal700)
                    : Image.asset(
                        assetPath,
                        width: 56,
                        height: 44,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) =>
                            Icon(icon, color: AppColors.teal700),
                      ),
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

  Widget _buildCollections() {
    final sellerEssentials = EditorialCollections.byId('seller-essentials');
    final bundlingProducts = catalog
        .collectionProducts('bundling-pilihan')
        .take(3)
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (sellerEssentials != null) ...[
          _buildSellerEssentials(sellerEssentials),
          const SizedBox(height: AppSpacing.xl),
        ],
        if (bundlingProducts.isNotEmpty) ...[
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Bundling Pilihan',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                onPressed: () => widget.onOpenCommerce('bundling-pilihan'),
                child: const Text('Lihat semua'),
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
    const copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SELLER ESSENTIALS',
          style: TextStyle(
            color: AppColors.teal700,
            fontWeight: FontWeight.w800,
            letterSpacing: .4,
          ),
        ),
        SizedBox(height: AppSpacing.xs),
        Text(
          'Siap jualan, siap tumbuh.',
          style: TextStyle(
            color: AppColors.navy900,
            fontSize: 20,
            height: 1.15,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: AppSpacing.sm),
        Text(
          'Perlengkapan pilihan untuk bisnis yang terus berkembang.',
          style: TextStyle(color: AppColors.slate500, height: 1.35),
        ),
      ],
    );
    const artwork = SizedBox(
      width: 88,
      height: 88,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
        child: Center(
          child: Image(
            image: AssetImage(
              'assets/category_icons/ic-commerce-seller-tools-128.webp',
            ),
            width: 64,
            height: 64,
            fit: BoxFit.contain,
            semanticLabel: 'Alat Seller',
          ),
        ),
      ),
    );
    return Card(
      color: UiPalette.studio,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.onOpenCommerce(collection.id),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 300 || textScale >= 1.6) {
                return const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    copy,
                    SizedBox(height: AppSpacing.md),
                    Align(alignment: Alignment.centerRight, child: artwork),
                  ],
                );
              }
              return const Row(
                children: [
                  Expanded(child: copy),
                  SizedBox(width: AppSpacing.md),
                  artwork,
                ],
              );
            },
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

  void _showUnavailable(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$feature belum tersedia di demo ini.')),
    );
  }
}
