enum CatalogSort { relevance, priceAscending, priceDescending, newest }

String normalizeCatalogText(String value) {
  return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}

class CatalogQuery {
  final String query;
  final String? categorySlug;
  final Set<String> categorySlugs;
  final String? collectionId;
  final int? minPrice;
  final int? maxPrice;
  final bool inStockOnly;
  final CatalogSort sort;

  const CatalogQuery({
    this.query = '',
    this.categorySlug,
    this.categorySlugs = const {},
    this.collectionId,
    this.minPrice,
    this.maxPrice,
    this.inStockOnly = false,
    this.sort = CatalogSort.relevance,
  });

  CatalogQuery copyWith({
    String? query,
    Object? categorySlug = _unset,
    Set<String>? categorySlugs,
    Object? collectionId = _unset,
    Object? minPrice = _unset,
    Object? maxPrice = _unset,
    bool? inStockOnly,
    CatalogSort? sort,
  }) {
    return CatalogQuery(
      query: query ?? this.query,
      categorySlug: identical(categorySlug, _unset)
          ? this.categorySlug
          : categorySlug as String?,
      categorySlugs: categorySlugs ?? this.categorySlugs,
      collectionId: identical(collectionId, _unset)
          ? this.collectionId
          : collectionId as String?,
      minPrice: identical(minPrice, _unset)
          ? this.minPrice
          : minPrice as int?,
      maxPrice: identical(maxPrice, _unset)
          ? this.maxPrice
          : maxPrice as int?,
      inStockOnly: inStockOnly ?? this.inStockOnly,
      sort: sort ?? this.sort,
    );
  }

  CatalogQuery withoutContext() {
    return copyWith(categorySlug: null, collectionId: null);
  }

  String get normalizedQuery => normalizeCatalogText(query);

  bool get hasActiveFilters {
    return categorySlugs.isNotEmpty ||
        minPrice != null ||
        maxPrice != null ||
        inStockOnly ||
        sort != CatalogSort.relevance;
  }

  @override
  bool operator ==(Object other) {
    if (other is! CatalogQuery) return false;
    return query == other.query &&
        categorySlug == other.categorySlug &&
        collectionId == other.collectionId &&
        minPrice == other.minPrice &&
        maxPrice == other.maxPrice &&
        inStockOnly == other.inStockOnly &&
        sort == other.sort &&
        _sameSet(categorySlugs, other.categorySlugs);
  }

  @override
  int get hashCode => Object.hash(
    query,
    categorySlug,
    collectionId,
    minPrice,
    maxPrice,
    inStockOnly,
    sort,
    categorySlugs.toList()..sort(),
  );

  static bool _sameSet(Set<String> first, Set<String> second) {
    return first.length == second.length && first.containsAll(second);
  }
}

const _unset = Object();
