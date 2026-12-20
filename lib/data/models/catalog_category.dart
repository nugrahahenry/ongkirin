class CatalogCategory {
  final String id;
  final String slug;
  final String name;
  final int sortOrder;
  final bool isActive;

  const CatalogCategory({
    required this.id,
    required this.slug,
    required this.name,
    required this.sortOrder,
    required this.isActive,
  });

  factory CatalogCategory.fromJson(Map<String, dynamic> json) {
    return CatalogCategory(
      id: '${json['id'] ?? ''}',
      slug: '${json['slug'] ?? ''}',
      name: '${json['name'] ?? ''}',
      sortOrder: _int(json['sort_order']),
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  static int _int(dynamic value) {
    if (value is num && value.isFinite) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }
}
