import 'package:flutter/material.dart';

import '../../core/formatting/formatters.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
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
    final canAdd = product.hasValidPrice && available != null && available > 0;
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
                SizedBox(
                  width: double.infinity,
                  height: AppSizes.minTouch,
                  child: _buildAction(canAdd),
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
        onPressed: onOpenAccount,
        icon: const Icon(Icons.login_rounded, size: 18),
        label: const Text('Masuk untuk beli'),
      );
    }
    if (pending) {
      return FilledButton.tonalIcon(
        onPressed: null,
        icon: const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        label: const Text('Menambahkan...'),
      );
    }
    return FilledButton.tonalIcon(
      onPressed: canAdd ? onAdd : null,
      icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
      label: Text(canAdd ? 'Tambah' : 'Tidak tersedia'),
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
    return Container(
      decoration: BoxDecoration(
        color: AppColors.mint,
        borderRadius: BorderRadius.circular(AppRadii.input),
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.inventory_2_outlined,
        color: AppColors.teal700,
        size: 34,
      ),
    );
  }
}
