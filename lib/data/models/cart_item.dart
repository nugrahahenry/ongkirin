import 'product.dart';

class CartItem {
  final String id;
  final String productId;
  final int quantity;
  final Product? product;

  const CartItem({
    required this.id,
    required this.productId,
    required this.quantity,
    this.product,
  });

  factory CartItem.fromJson(
    Map<String, dynamic> json, {
    String? galleryOrigin,
  }) {
    final rawProduct = json['product'];
    return CartItem(
      id: '${json['id'] ?? ''}',
      productId: '${json['product_id'] ?? ''}',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      product: rawProduct is Map<String, dynamic>
          ? Product.fromJson(rawProduct, galleryOrigin: galleryOrigin)
          : null,
    );
  }

  int get lineTotal => (product?.price ?? 0) * quantity;

  bool get isAvailable => product?.isAvailableFor(quantity) ?? false;
}
