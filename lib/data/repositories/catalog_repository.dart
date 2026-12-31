import '../models/catalog_category.dart';
import '../models/catalog_page.dart';
import '../models/catalog_query.dart';
import '../models/product.dart';

abstract interface class CatalogRepository {
  Future<CatalogPage> fetchPage(
    CatalogQuery query, {
    String? cursor,
    bool refresh = false,
  });

  Future<List<CatalogCategory>> fetchCategories();
}

class CatalogQueryException implements Exception {
  final String message;

  const CatalogQueryException(this.message);

  @override
  String toString() => message;
}

class CatalogDiscovery {
  const CatalogDiscovery._();

  static CatalogPage discover({
    required List<Product> source,
    required CatalogQuery query,
    required bool sourceComplete,
    required DateTime fetchedAt,
    String? cursor,
    int pageSize = 20,
  }) {
    _validate(query);
    final collection = EditorialCollections.byId(query.collectionId);
    final scopedCategory = query.categorySlug == null
        ? null
        : normalizeCatalogText(query.categorySlug!);
    final selectedCategories = query.categorySlugs
        .map(normalizeCatalogText)
        .toSet();
    final curatedOrder = collection == null
        ? const <String, int>{}
        : {
            for (var index = 0; index < collection.skus.length; index++)
              collection.skus[index]: index,
          };
    final normalizedQuery = query.normalizedQuery;
    final filtered = source.where((product) {
      if (!product.isActive) return false;
      if (scopedCategory != null &&
          normalizeCatalogText(product.category?.slug ?? '') !=
              scopedCategory) {
        return false;
      }
      if (selectedCategories.isNotEmpty &&
          !selectedCategories.contains(
            normalizeCatalogText(product.category?.slug ?? ''),
          )) {
        return false;
      }
      if (collection != null &&
          (product.sku == null || !collection.skus.contains(product.sku))) {
        return false;
      }
      if (!_matchesQuery(product, normalizedQuery)) return false;
      if (query.minPrice != null &&
          (!product.hasValidPrice || product.price < query.minPrice!)) {
        return false;
      }
      if (query.maxPrice != null &&
          (!product.hasValidPrice || product.price > query.maxPrice!)) {
        return false;
      }
      if (query.inStockOnly &&
          (product.availableQuantity == null ||
              product.availableQuantity! <= 0)) {
        return false;
      }
      return true;
    }).toList();

    if (query.sort == CatalogSort.newest &&
        filtered.any((product) => product.createdAt == null)) {
      throw const CatalogQueryException(
        'Urutan terbaru belum tersedia karena tanggal produk belum lengkap.',
      );
    }

    filtered.sort(
      (first, second) => _compareProducts(
        first,
        second,
        query: query,
        normalizedQuery: normalizedQuery,
        curatedOrder: curatedOrder,
      ),
    );

    final total = sourceComplete ? filtered.length : null;
    final offset = _parseCursor(cursor);
    final page = filtered.skip(offset).take(pageSize).toList(growable: false);
    final hasMore = offset + page.length < filtered.length;
    return CatalogPage(
      activeCatalog: source
          .where((product) => product.isActive)
          .toList(growable: false),
      products: page,
      total: total,
      nextCursor: hasMore ? '${offset + page.length}' : null,
      isComplete: sourceComplete,
      fetchedAt: fetchedAt,
    );
  }

  static bool _matchesQuery(Product product, String normalizedQuery) {
    if (normalizedQuery.isEmpty) return true;
    final haystack = normalizeCatalogText(
      '${product.name} ${product.sku ?? ''}',
    );
    return normalizedQuery.split(' ').every(haystack.contains);
  }

  static int _compareProducts(
    Product first,
    Product second, {
    required CatalogQuery query,
    required String normalizedQuery,
    required Map<String, int> curatedOrder,
  }) {
    if (query.sort == CatalogSort.priceAscending ||
        query.sort == CatalogSort.priceDescending) {
      final priceComparison = _compareNullableInt(
        first.hasValidPrice ? first.price : null,
        second.hasValidPrice ? second.price : null,
      );
      if (priceComparison != 0) {
        return query.sort == CatalogSort.priceAscending
            ? priceComparison
            : -priceComparison;
      }
    } else if (query.sort == CatalogSort.newest) {
      final newest = second.createdAt!.compareTo(first.createdAt!);
      if (newest != 0) return newest;
    } else if (curatedOrder.isNotEmpty && normalizedQuery.isEmpty) {
      final firstOrder = curatedOrder[first.sku] ?? 1 << 30;
      final secondOrder = curatedOrder[second.sku] ?? 1 << 30;
      if (firstOrder != secondOrder) return firstOrder.compareTo(secondOrder);
    } else if (normalizedQuery.isNotEmpty) {
      final firstRank = _relevanceRank(first, normalizedQuery);
      final secondRank = _relevanceRank(second, normalizedQuery);
      if (firstRank != secondRank) return firstRank.compareTo(secondRank);
    }

    final name = normalizeCatalogText(
      first.name,
    ).compareTo(normalizeCatalogText(second.name));
    if (name != 0) return name;
    return (first.sku ?? first.id).compareTo(second.sku ?? second.id);
  }

  static int _relevanceRank(Product product, String query) {
    final name = normalizeCatalogText(product.name);
    final sku = normalizeCatalogText(product.sku ?? '');
    if (query == name || query == sku) return 0;
    if (name.startsWith(query) || sku.startsWith(query)) return 1;
    return 2;
  }

  static int _compareNullableInt(int? first, int? second) {
    if (first == null && second == null) return 0;
    if (first == null) return 1;
    if (second == null) return -1;
    return first.compareTo(second);
  }

  static int _parseCursor(String? cursor) {
    final value = int.tryParse(cursor ?? '0') ?? 0;
    return value < 0 ? 0 : value;
  }

  static void _validate(CatalogQuery query) {
    if (query.minPrice != null && query.minPrice! < 0 ||
        query.maxPrice != null && query.maxPrice! < 0 ||
        query.minPrice != null &&
            query.maxPrice != null &&
            query.minPrice! > query.maxPrice!) {
      throw const CatalogQueryException('Batas harga tidak valid.');
    }
  }
}
