import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/catalog_category.dart';
import '../../data/models/catalog_page.dart';
import '../../data/models/catalog_query.dart';
import '../../data/models/product.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../data/services/supabase_rest_service.dart';

class CatalogController extends ChangeNotifier {
  final CatalogRepository repository;

  CatalogQuery query = const CatalogQuery();
  List<Product> products = const [];
  // Home should keep the unfiltered catalog when the shop narrows its results.
  List<Product> homeProducts = const [];
  List<CatalogCategory> categories = const [];
  int? total;
  String? nextCursor;
  DateTime? fetchedAt;
  String? errorMessage;
  String? staleErrorMessage;
  String? categoriesError;
  bool isLoading = false;
  bool isRefreshing = false;
  bool isLoadingCategories = false;
  bool isComplete = false;
  bool _initialized = false;
  bool _disposed = false;
  int _requestEpoch = 0;
  int _categoryEpoch = 0;
  Timer? _searchTimer;

  CatalogController({required this.repository});

  bool get hasMore => nextCursor != null;

  bool get supportsNewest =>
      products.isNotEmpty &&
      products.every((product) => product.createdAt != null);

  List<EditorialCollection> get visibleCollections {
    return EditorialCollections.all
        .where((collection) => collectionProducts(collection.id).isNotEmpty)
        .toList(growable: false);
  }

  List<Product> collectionProducts(String collectionId) {
    final collection = EditorialCollections.byId(collectionId);
    if (collection == null) return const [];
    final bySku = {
      for (final product in homeProducts)
        if (product.sku != null) product.sku!: product,
    };
    return [
      for (final sku in collection.skus)
        if (bySku[sku] != null) bySku[sku]!,
    ];
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    unawaited(loadCategories());
    await load();
  }

  Future<void> load({CatalogQuery? nextQuery, bool refresh = false}) async {
    final requestedQuery = nextQuery ?? query;
    final queryChanged = requestedQuery != query;
    query = requestedQuery;
    final epoch = ++_requestEpoch;
    _searchTimer?.cancel();
    if (queryChanged) {
      products = const [];
      total = null;
      nextCursor = null;
      fetchedAt = null;
      isComplete = false;
    }
    if (products.isEmpty || queryChanged) {
      isLoading = true;
    } else {
      isRefreshing = true;
    }
    errorMessage = null;
    staleErrorMessage = null;
    notifyListeners();
    try {
      final page = await repository.fetchPage(query, refresh: refresh);
      if (_disposed || epoch != _requestEpoch) return;
      _applyPage(page, replace: true);
    } catch (error) {
      if (_disposed || epoch != _requestEpoch) return;
      _setError(error, hadData: products.isNotEmpty);
    } finally {
      if (!_disposed && epoch == _requestEpoch) {
        isLoading = false;
        isRefreshing = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    final cursor = nextCursor;
    if (cursor == null || isLoading || isRefreshing) return;
    final epoch = ++_requestEpoch;
    isRefreshing = true;
    staleErrorMessage = null;
    notifyListeners();
    try {
      final page = await repository.fetchPage(query, cursor: cursor);
      if (_disposed || epoch != _requestEpoch) return;
      _applyPage(page, replace: false);
    } catch (error) {
      if (_disposed || epoch != _requestEpoch) return;
      _setError(error, hadData: products.isNotEmpty);
    } finally {
      if (!_disposed && epoch == _requestEpoch) {
        isRefreshing = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadCategories() async {
    final epoch = ++_categoryEpoch;
    isLoadingCategories = true;
    categoriesError = null;
    notifyListeners();
    try {
      final loaded = await repository.fetchCategories();
      if (_disposed || epoch != _categoryEpoch) return;
      categories = loaded
          .where((category) => category.isActive)
          .toList(growable: false);
    } catch (error) {
      if (_disposed || epoch != _categoryEpoch) return;
      categoriesError = _safeMessage(error);
    } finally {
      if (!_disposed && epoch == _categoryEpoch) {
        isLoadingCategories = false;
        notifyListeners();
      }
    }
  }

  void scheduleSearch(String value) {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 400), () {
      load(nextQuery: query.copyWith(query: value));
    });
  }

  void submitSearch(String value) {
    _searchTimer?.cancel();
    load(nextQuery: query.copyWith(query: value));
  }

  void clearSearch() {
    _searchTimer?.cancel();
    load(nextQuery: query.copyWith(query: ''));
  }

  void clearError() {
    errorMessage = null;
    staleErrorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _requestEpoch++;
    _categoryEpoch++;
    _searchTimer?.cancel();
    super.dispose();
  }

  void _applyPage(CatalogPage page, {required bool replace}) {
    if (replace) {
      products = page.products;
    } else {
      final known = {for (final product in products) product.id};
      products = [
        ...products,
        ...page.products.where((product) => known.add(product.id)),
      ];
    }
    if (page.activeCatalog != null) {
      homeProducts = page.activeCatalog!;
    } else if (query == const CatalogQuery()) {
      homeProducts = products;
    }
    total = page.total;
    nextCursor = page.nextCursor;
    fetchedAt = page.fetchedAt;
    isComplete = page.isComplete;
    errorMessage = null;
    staleErrorMessage = null;
  }

  void _setError(Object error, {required bool hadData}) {
    final message = _safeMessage(error);
    if (hadData) {
      staleErrorMessage = message;
    } else {
      errorMessage = message;
    }
  }

  String _safeMessage(Object error) {
    if (error is CatalogQueryException) return error.message;
    if (error is SupabaseRestException) return error.message;
    return 'Katalog belum dapat dimuat. Periksa koneksi lalu coba lagi.';
  }
}
