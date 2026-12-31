import 'catalog_category.dart';

class Product {
  final String id;
  final String name;
  final String slug;
  final String description;
  final int price;
  final int stock;
  final String? imageUrl;
  final bool isActive;
  final String? sku;
  final String? categoryId;
  final CatalogCategory? category;
  final int? weightGrams;
  final String? unitLabel;
  final int? reservedStock;
  final bool hasReservedStockField;
  final bool hasValidPrice;
  final bool hasValidStock;
  final bool isBundle;
  final bool isDemo;
  final DateTime? createdAt;

  const Product({
    required this.id,
    required this.name,
    required this.slug,
    required this.description,
    required this.price,
    required this.stock,
    required this.imageUrl,
    required this.isActive,
    this.sku,
    this.categoryId,
    this.category,
    this.weightGrams,
    this.unitLabel,
    this.reservedStock,
    this.hasReservedStockField = false,
    this.hasValidPrice = true,
    this.hasValidStock = true,
    this.isBundle = false,
    this.isDemo = false,
    this.createdAt,
  });

  factory Product.fromJson(Map<String, dynamic> json, {String? galleryOrigin}) {
    final parsedPrice = _nonNegativeInt(json['price']);
    final parsedStock = _nonNegativeInt(json['stock']);
    final reservationFieldPresent = json.containsKey('reserved_stock');
    final parsedReservedStock = reservationFieldPresent
        ? _nonNegativeInt(json['reserved_stock'])
        : null;
    final rawCategory = json['category'];
    return Product(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      slug: '${json['slug'] ?? ''}',
      description: '${json['description'] ?? ''}',
      price: parsedPrice ?? 0,
      stock: parsedStock ?? 0,
      imageUrl:
          _stringOrNull(json['image_url']) ??
          _galleryCover(json, galleryOrigin),
      isActive: json['is_active'] as bool? ?? true,
      sku: _stringOrNull(json['sku']),
      categoryId: _stringOrNull(json['category_id']),
      category: rawCategory is Map<String, dynamic>
          ? CatalogCategory.fromJson(rawCategory)
          : null,
      weightGrams: _positiveInt(json['weight_grams']),
      unitLabel: _stringOrNull(json['unit_label']),
      reservedStock: parsedReservedStock,
      hasReservedStockField: reservationFieldPresent,
      hasValidPrice: parsedPrice != null,
      hasValidStock: parsedStock != null,
      isBundle: json['is_bundle'] as bool? ?? false,
      isDemo: json['is_demo'] as bool? ?? false,
      createdAt: DateTime.tryParse('${json['created_at'] ?? ''}'),
    );
  }

  // The embedded gallery is limited to the first image by PostgREST.
  // A cover must belong to this product and a public, trusted image path.
  static String? _galleryCover(Map<String, dynamic> json, String? origin) {
    final images = json['product_images'];
    if (origin == null || images is! List || images.length != 1) return null;
    final row = images.first;
    if (row is! Map ||
        _stringOrNull(json['id']) == null ||
        row['product_id'] != json['id'] ||
        row['image_url'] is! String) {
      return null;
    }
    final uri = Uri.tryParse((row['image_url'] as String).trim());
    if (uri == null ||
        !uri.isScheme('http') && !uri.isScheme('https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.origin != origin ||
        uri.hasQuery ||
        uri.hasFragment ||
        !uri.path.startsWith('/storage/v1/object/public/') ||
        uri.pathSegments.last.isEmpty) {
      return null;
    }
    return uri.toString();
  }

  Product copyWith({CatalogCategory? category}) {
    return Product(
      id: id,
      name: name,
      slug: slug,
      description: description,
      price: price,
      stock: stock,
      imageUrl: imageUrl,
      isActive: isActive,
      sku: sku,
      categoryId: categoryId,
      category: category ?? this.category,
      weightGrams: weightGrams,
      unitLabel: unitLabel,
      reservedStock: reservedStock,
      hasReservedStockField: hasReservedStockField,
      hasValidPrice: hasValidPrice,
      hasValidStock: hasValidStock,
      isBundle: isBundle,
      isDemo: isDemo,
      createdAt: createdAt,
    );
  }

  int? get availableQuantity {
    if (!hasValidStock) return null;
    if (!hasReservedStockField) return stock;
    if (reservedStock == null || reservedStock! > stock) return null;
    return stock - reservedStock!;
  }

  bool get hasValidAvailability => availableQuantity != null;

  bool isAvailableFor(int quantity) {
    final available = availableQuantity;
    return isActive &&
        hasValidPrice &&
        quantity > 0 &&
        available != null &&
        available >= quantity;
  }

  static int? _nonNegativeInt(dynamic value) {
    if (value is num &&
        value.isFinite &&
        value >= 0 &&
        value == value.toInt()) {
      return value.toInt();
    }
    return null;
  }

  static int? _positiveInt(dynamic value) {
    final parsed = _nonNegativeInt(value);
    return parsed != null && parsed > 0 ? parsed : null;
  }

  static String? _stringOrNull(dynamic value) {
    if (value == null) return null;
    final text = '$value'.trim();
    return text.isEmpty ? null : text;
  }
}
