import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/data/models/catalog_category.dart';
import 'package:ongkirin/data/models/catalog_page.dart';
import 'package:ongkirin/data/models/catalog_query.dart';
import 'package:ongkirin/data/models/product.dart';
import 'package:ongkirin/data/repositories/catalog_repository.dart';
import 'package:ongkirin/features/catalog/catalog_controller.dart';

void main() {
  test('stale catalog response cannot replace the latest query', () async {
    final repository = _DeferredCatalogRepository();
    final controller = CatalogController(repository: repository);

    final first = controller.load(
      nextQuery: const CatalogQuery(query: 'pertama'),
    );
    final second = controller.load(
      nextQuery: const CatalogQuery(query: 'terbaru'),
    );

    repository.complete(
      'terbaru',
      _page(_product('latest')),
    );
    await second;
    repository.complete(
      'pertama',
      _page(_product('stale')),
    );
    await first;

    expect(controller.products.single.id, 'latest');
    expect(controller.query.query, 'terbaru');
    controller.dispose();
  });

  test('disposed controller ignores a late catalog response', () async {
    final repository = _DeferredCatalogRepository();
    final controller = CatalogController(repository: repository);
    final request = controller.load();
    controller.dispose();
    repository.complete('', _page(_product('late')));
    await request;
    expect(controller.products, isEmpty);
  });
}

CatalogPage _page(Product product) {
  return CatalogPage(
    products: [product],
    total: 1,
    nextCursor: null,
    isComplete: true,
    fetchedAt: DateTime.utc(2026, 12, 20),
  );
}

Product _product(String id) {
  return Product(
    id: id,
    name: id,
    slug: id,
    description: '',
    price: 1000,
    stock: 1,
    imageUrl: null,
    isActive: true,
    sku: id,
  );
}

class _DeferredCatalogRepository implements CatalogRepository {
  final _pending = <String, Completer<CatalogPage>>{};

  @override
  Future<CatalogPage> fetchPage(
    CatalogQuery query, {
    String? cursor,
    bool refresh = false,
  }) {
    final completer = Completer<CatalogPage>();
    _pending[query.query] = completer;
    return completer.future;
  }

  @override
  Future<List<CatalogCategory>> fetchCategories() async => const [];

  void complete(String query, CatalogPage page) {
    final completer = _pending.remove(query);
    completer?.complete(page);
  }
}
