import 'product.dart';

class FavoriteItem {
  final String productId;
  final Product? product;

  const FavoriteItem({required this.productId, this.product});

  factory FavoriteItem.fromJson(Map<String, dynamic> json) {
    final rawProduct = json['product'];
    return FavoriteItem(
      productId: '${json['product_id'] ?? ''}',
      product: rawProduct is Map<String, dynamic>
          ? Product.fromJson(rawProduct)
          : null,
    );
  }
}
