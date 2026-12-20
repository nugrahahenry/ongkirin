class ProductImage {
  final String id;
  final String productId;
  final String imageUrl;
  final String altText;
  final int sortOrder;

  const ProductImage({
    required this.id,
    required this.productId,
    required this.imageUrl,
    required this.altText,
    required this.sortOrder,
  });

  factory ProductImage.fromJson(Map<String, dynamic> json) {
    return ProductImage(
      id: '${json['id'] ?? ''}',
      productId: '${json['product_id'] ?? ''}',
      imageUrl: '${json['image_url'] ?? ''}'.trim(),
      altText: '${json['alt_text'] ?? ''}'.trim(),
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
    );
  }
}
