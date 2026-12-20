import 'product.dart';

class BundleItem {
  final String bundleProductId;
  final String componentProductId;
  final int quantity;
  final Product? component;

  const BundleItem({
    required this.bundleProductId,
    required this.componentProductId,
    required this.quantity,
    this.component,
  });

  factory BundleItem.fromJson(Map<String, dynamic> json) {
    final rawComponent = json['component'];
    return BundleItem(
      bundleProductId: '${json['bundle_product_id'] ?? ''}',
      componentProductId: '${json['component_product_id'] ?? ''}',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      component: rawComponent is Map<String, dynamic>
          ? Product.fromJson(rawComponent)
          : null,
    );
  }
}
