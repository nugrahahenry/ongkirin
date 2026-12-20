import '../models/catalog_category.dart';
import '../models/catalog_page.dart';
import '../models/catalog_query.dart';
import '../models/product.dart';
import '../services/supabase_rest_service.dart';
import 'catalog_repository.dart';

class SupabaseCatalogRepository implements CatalogRepository {
  final SupabaseRestService service;
  CatalogRemotePage? _source;
  List<CatalogCategory>? _categories;

  SupabaseCatalogRepository({required this.service});

  @override
  Future<CatalogPage> fetchPage(
    CatalogQuery query, {
    String? cursor,
    bool refresh = false,
  }) async {
    if (refresh) {
      _source = null;
      _categories = null;
    }
    final source = await _loadSource();
    return CatalogDiscovery.discover(
      source: source.products,
      query: query,
      cursor: cursor,
      sourceComplete: source.isComplete,
      fetchedAt: source.fetchedAt,
    );
  }

  @override
  Future<List<CatalogCategory>> fetchCategories() async {
    final cached = _categories;
    if (cached != null) return cached;
    final categories = await service.fetchCatalogCategories();
    _categories = categories;
    return categories;
  }

  Future<CatalogRemotePage> _loadSource() async {
    final cached = _source;
    if (cached != null) return cached;
    final remote = await service.fetchCatalogProducts();
    final categories = await _loadCategoriesSafely();
    final byId = {for (final category in categories) category.id: category};
    final enriched = remote.products
        .map(
          (product) => product.category == null
              ? product.copyWith(
                  category: byId[_categoryId(product)],
                )
              : product,
        )
        .toList(growable: false);
    final source = CatalogRemotePage(
      products: enriched,
      total: remote.total,
      isComplete: remote.isComplete,
      extendedSchema: remote.extendedSchema,
      fetchedAt: remote.fetchedAt,
    );
    _source = source;
    return source;
  }

  Future<List<CatalogCategory>> _loadCategoriesSafely() async {
    try {
      return await fetchCategories();
    } on SupabaseRestException {
      return const [];
    }
  }

  String? _categoryId(Product product) {
    return product.categoryId;
  }
}
