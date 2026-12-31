import 'package:flutter/material.dart';

import '../../data/models/product.dart';
import '../theme/app_tokens.dart';
import 'product_artwork_placeholder.dart';

/// Product rows show only their own photo or a neutral category symbol.
class ProductThumbnail extends StatelessWidget {
  final Product? product;
  final double size;

  const ProductThumbnail({super.key, required this.product, this.size = 64});

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(product?.imageUrl?.trim() ?? '');
    final placeholder = ProductArtworkPlaceholder(
      productName: product?.name ?? 'Produk',
      iconSize: size * .44,
    );
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.input),
        child:
            uri != null &&
                (uri.isScheme('http') || uri.isScheme('https')) &&
                uri.host.isNotEmpty &&
                uri.userInfo.isEmpty
            ? Image.network(
                uri.toString(),
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => placeholder,
              )
            : placeholder,
      ),
    );
  }
}
