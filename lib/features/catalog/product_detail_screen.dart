import 'package:flutter/material.dart';

import '../../core/formatting/formatters.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/ui_palette.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../core/widgets/ongkirin_skeleton.dart';
import '../../core/widgets/product_artwork_placeholder.dart';
import '../../core/widgets/product_thumbnail.dart';
import '../../data/models/product.dart';
import '../../data/services/supabase_rest_service.dart';
import '../commerce/commerce_controller.dart';
import 'product_detail_controller.dart';

class ProductDetailScreen extends StatefulWidget {
  final String productId;
  final SupabaseRestService service;
  final CommerceController commerceController;
  final VoidCallback onOpenAccount;

  const ProductDetailScreen({
    super.key,
    required this.productId,
    required this.service,
    required this.commerceController,
    required this.onOpenAccount,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late final ProductDetailController _controller;
  int _quantity = 1;
  bool _viewed = false;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    _controller = ProductDetailController(
      service: widget.service,
      productId: widget.productId,
    )..addListener(_recordDetail);
    _controller.load();
  }

  void _recordDetail() {
    if (_viewed ||
        _controller.isLoading ||
        _controller.product?.id != widget.productId) {
      return;
    }
    _viewed = true;
    widget.commerceController.visits?.openDetail(widget.productId);
  }

  @override
  void dispose() {
    _controller.removeListener(_recordDetail);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Scaffold(
          appBar: OngkirinHeader(
            title: 'Detail Produk',
            light: true,
            backgroundAsset:
                'assets/brand/motifs/brand-bg-header-wave-mint.png',
            onBack: () => Navigator.of(context).pop(),
          ),
          body: SafeArea(child: _buildBody()),
        );
      },
    );
  }

  Widget _buildBody() {
    if (_controller.isLoading && _controller.product == null) {
      return const OngkirinOrderDetailSkeleton();
    }
    if (_controller.product == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          EmptyState(
            title: 'Produk tidak tersedia',
            message:
                _controller.errorMessage ??
                'Produk ini sudah tidak tersedia atau belum dapat dimuat.',
            icon: Icons.inventory_2_outlined,
            onAction: () => Navigator.of(context).pop(),
            actionLabel: 'Kembali ke katalog',
          ),
        ],
      );
    }
    final product = _controller.product!;
    final maxQuantity = product.availableQuantity;
    if (maxQuantity != null && _quantity > maxQuantity) {
      _quantity = maxQuantity == 0 ? 1 : maxQuantity;
    }
    final detailsColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          product.name,
          style: const TextStyle(
            color: AppColors.navy900,
            fontSize: 25,
            height: 1.16,
            fontWeight: FontWeight.w800,
            letterSpacing: -.45,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          product.hasValidPrice
              ? OngkirinFormatters.idr(product.price)
              : 'Harga belum tersedia',
          style: const TextStyle(
            color: AppColors.teal700,
            fontSize: 22,
            height: 1.2,
            fontWeight: FontWeight.w800,
            letterSpacing: -.3,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _buildAvailability(product),
        const SizedBox(height: AppSpacing.lg),
        _buildSpecs(product),
        if (product.description.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          const Text(
            'Deskripsi',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(product.description, style: const TextStyle(height: 1.5)),
        ],
        if (product.isBundle) ...[
          const SizedBox(height: AppSpacing.xl),
          _buildBundle(product),
        ],
        const SizedBox(height: AppSpacing.xl),
        _buildPurchaseArea(product),
      ],
    );
    return RefreshIndicator(
      onRefresh: () => _controller.load(refresh: true),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final split = constraints.maxWidth >= 760;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizes.contentMaxWidth,
              ),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  120,
                ),
                children: [
                  if (split)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 5, child: _buildGallery(product)),
                        const SizedBox(width: AppSpacing.xl),
                        Expanded(flex: 6, child: detailsColumn),
                      ],
                    )
                  else ...[
                    _buildGallery(product),
                    const SizedBox(height: AppSpacing.xl),
                    detailsColumn,
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildGallery(Product product) {
    final image = _controller.selectedImage;
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: UiPalette.studio,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.card),
              child: image == null
                  ? _placeholder(product.name)
                  : Image.network(
                      image.imageUrl,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => _placeholder(product.name),
                    ),
            ),
          ),
        ),
        if (_controller.gallery.length > 1) ...[
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 56,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _controller.gallery.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (context, index) {
                final selected = index == _controller.selectedImageIndex;
                return Semantics(
                  button: true,
                  selected: selected,
                  label: 'Foto ${index + 1}',
                  child: InkWell(
                    onTap: () => _controller.selectImage(index),
                    borderRadius: BorderRadius.circular(AppRadii.input),
                    child: Container(
                      width: 56,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadii.input),
                        border: Border.all(
                          color: selected
                              ? AppColors.teal700
                              : AppColors.slate200,
                          width: selected ? 2 : 1,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.network(
                        _controller.gallery[index].imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _placeholder(product.name),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _placeholder(String productName) {
    return ProductArtworkPlaceholder(productName: productName, iconSize: 52);
  }

  Widget _buildAvailability(Product product) {
    final available = product.availableQuantity;
    final unknown = !product.hasValidAvailability;
    final label = unknown
        ? 'Ketersediaan belum tersedia'
        : available == 0
        ? 'Habis'
        : '$available tersedia';
    final fg = unknown
        ? AppColors.slate500
        : available == 0
        ? AppColors.error
        : AppColors.success;
    final bg = unknown
        ? AppColors.slate200
        : available == 0
        ? UiPalette.errorSurface
        : AppColors.successSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            unknown
                ? Icons.help_outline_rounded
                : available == 0
                ? Icons.remove_circle_outline
                : Icons.check_circle_outline,
            size: 18,
            color: fg,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(color: fg, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecs(Product product) {
    final specs = <({IconData icon, String label, String value})>[
      if (product.weightGrams != null)
        (
          icon: Icons.scale_outlined,
          label: 'Berat',
          value: OngkirinFormatters.grams(product.weightGrams),
        ),
      if (product.unitLabel != null)
        (
          icon: Icons.straighten_rounded,
          label: 'Satuan',
          value: product.unitLabel!,
        ),
      if (product.sku != null)
        (icon: Icons.qr_code_2_rounded, label: 'SKU', value: product.sku!),
    ];
    if (specs.isEmpty) return const SizedBox.shrink();
    final reduced = MediaQuery.disableAnimationsOf(context);
    final card = Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.mint, Color(0xFFF3FAF7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFCDE7DD)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.inventory_2_outlined,
                size: 19,
                color: AppColors.teal700,
              ),
              SizedBox(width: 8),
              Text(
                'Spesifikasi',
                style: TextStyle(
                  color: AppColors.navy900,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ...specs.map(
            (entry) => Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 1),
              child: Row(
                children: [
                  Icon(entry.icon, size: 17, color: AppColors.teal700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.md,
                      runSpacing: 2,
                      children: [
                        Text(
                          entry.label,
                          style: const TextStyle(
                            color: UiPalette.textSecondary,
                          ),
                        ),
                        Text(
                          entry.value,
                          style: const TextStyle(
                            color: AppColors.navy900,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (reduced) return card;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 8),
          child: child,
        ),
      ),
      child: card,
    );
  }

  Widget _buildBundle(Product product) {
    if (_controller.bundleDataUnavailable || _controller.bundleItems.isEmpty) {
      return const FeatureUnavailablePanel(
        title: 'Isi paket belum tersedia',
        message:
            'Pembelian bundling ditahan sampai komponen paket terverifikasi.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Isi paket',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.sm),
        Card(
          child: Column(
            children: _controller.bundleItems
                .map(
                  (item) => ListTile(
                    leading: ProductThumbnail(
                      product: item.component,
                      size: 44,
                    ),
                    title: Text(
                      item.component?.name ?? 'Komponen belum tersedia',
                    ),
                    subtitle: Text(
                      OngkirinFormatters.bundleQuantity(
                        item.quantity,
                        item.component?.unitLabel,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildPurchaseArea(Product product) {
    final canAdd =
        _controller.canAddToCart && !_controller.bundleDataUnavailable;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(10),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Jumlah',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Kurangi jumlah',
                onPressed: _quantity <= 1
                    ? null
                    : () => setState(() => _quantity--),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text(
                '$_quantity',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              IconButton(
                tooltip: 'Tambah jumlah',
                onPressed:
                    product.availableQuantity == null ||
                        _quantity >= product.availableQuantity!
                    ? null
                    : () => setState(() => _quantity++),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: double.infinity,
              minHeight: AppSizes.primaryActionMinHeight,
            ),
            child: FilledButton.icon(
              onPressed: _adding
                  ? null
                  : !widget.service.isSignedIn
                  ? widget.onOpenAccount
                  : canAdd
                  ? () => _addToCart(product)
                  : null,
              icon: _adding
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_shopping_cart_rounded),
              label: Text(
                !widget.service.isSignedIn
                    ? 'Masuk untuk tambah'
                    : canAdd
                    ? 'Tambah ke keranjang'
                    : 'Tidak tersedia',
              ),
            ),
          ),
          if (!canAdd && widget.service.isSignedIn) ...[
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Pembelian ditahan sampai harga, stok, dan paket terverifikasi.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.slate500, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _addToCart(Product product) async {
    if (_adding) return;
    setState(() => _adding = true);
    await widget.commerceController.addProductToCart(
      productId: product.id,
      quantity: _quantity,
    );
    if (!mounted) return;
    setState(() => _adding = false);
    final message = widget.commerceController.errorMessage == null
        ? '${product.name} ditambahkan ke keranjang.'
        : widget.commerceController.errorMessage!;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}
