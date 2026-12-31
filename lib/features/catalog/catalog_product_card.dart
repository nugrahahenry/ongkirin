import 'package:flutter/material.dart';

import '../../core/formatting/formatters.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/product_artwork_placeholder.dart';
import '../../data/models/product.dart';

class CatalogProductCard extends StatelessWidget {
  final Product product;
  final bool isSignedIn;
  final bool pending;
  final VoidCallback? onAdd;
  final VoidCallback? onOpenAccount;
  final VoidCallback? onOpenDetail;
  final bool isFavorite;
  final bool favoritePending;
  final VoidCallback? onToggleFavorite;

  const CatalogProductCard({
    super.key,
    required this.product,
    required this.isSignedIn,
    required this.pending,
    this.onAdd,
    this.onOpenAccount,
    this.onOpenDetail,
    this.isFavorite = false,
    this.favoritePending = false,
    this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final available = product.availableQuantity;
    final canAdd = product.isAvailableFor(1);
    final stockLabel = !product.hasValidAvailability
        ? 'Stok belum tersedia'
        : available == 0
        ? 'Habis'
        : '${available!} tersedia';
    final priceLabel = product.hasValidPrice
        ? OngkirinFormatters.idr(product.price)
        : 'Harga belum tersedia';

    return Semantics(
      container: true,
      label: '${product.name}. $priceLabel. $stockLabel',
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpenDetail,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    _buildImage(),
                    if (onToggleFavorite != null)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Material(
                          color: Colors.white.withAlpha(220),
                          shape: const CircleBorder(),
                          child: IconButton(
                            tooltip: isFavorite
                                ? 'Hapus dari favorit'
                                : 'Tambah ke favorit',
                            onPressed: favoritePending
                                ? null
                                : onToggleFavorite,
                            icon: favoritePending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    isFavorite
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    color: isFavorite
                                        ? AppColors.error
                                        : AppColors.navy900,
                                  ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  priceLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.teal700,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  stockLabel,
                  style: TextStyle(
                    color: available == 0
                        ? AppColors.error
                        : product.hasValidAvailability
                        ? AppColors.success
                        : AppColors.slate500,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: double.infinity,
                    minHeight: AppSizes.minTouch,
                  ),
                  child: Semantics(
                    label: product.name,
                    child: _buildAction(canAdd),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAction(bool canAdd) {
    if (!isSignedIn) {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          minimumSize: const Size(0, AppSizes.minTouch),
          textStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        onPressed: onOpenAccount,
        icon: const Icon(Icons.login_rounded, size: 16),
        label: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('Masuk untuk beli', maxLines: 1, softWrap: false),
        ),
      );
    }
    if (pending) {
      return FilledButton.tonalIcon(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          minimumSize: const Size(0, AppSizes.minTouch),
        ),
        onPressed: null,
        icon: const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        label: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('Menambahkan...', maxLines: 1, softWrap: false),
        ),
      );
    }
    return FilledButton.tonalIcon(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        minimumSize: const Size(0, AppSizes.minTouch),
      ),
      onPressed: canAdd ? onAdd : null,
      icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          canAdd ? 'Tambah' : 'Tidak tersedia',
          maxLines: 1,
          softWrap: false,
        ),
      ),
    );
  }

  Widget _buildImage() {
    final uri = product.imageUrl == null
        ? null
        : Uri.tryParse(product.imageUrl!);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      return AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.input),
          child: Image.network(
            uri.toString(),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _imagePlaceholder(),
          ),
        ),
      );
    }
    return AspectRatio(aspectRatio: 1, child: _imagePlaceholder());
  }

  Widget _imagePlaceholder() {
    return ProductArtworkPlaceholder(productName: product.name, iconSize: 34);
  }
}
