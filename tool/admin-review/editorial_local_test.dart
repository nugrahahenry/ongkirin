// Opt-in. Read public products through the local shop and the Flutter adapters.
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:ongkirin/core/config/supabase_config.dart';
import 'package:ongkirin/data/models/catalog_page.dart';
import 'package:ongkirin/data/models/catalog_query.dart';
import 'package:ongkirin/data/repositories/supabase_catalog_repository.dart';
import 'package:ongkirin/data/services/supabase_rest_service.dart';
import 'package:ongkirin/features/catalog/catalog_controller.dart';

class _LocalShopClient extends http.BaseClient {
  final _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (!SupabaseConfig.localShop ||
        request.url.origin != 'http://127.0.0.1:56821' ||
        !request.url.path.startsWith('/functions/v1/shop-local/') ||
        request.method != 'GET') {
      throw StateError('Local catalog reads only');
    }
    request.followRedirects = false;
    request.headers['origin'] = 'http://127.0.0.1:5194';
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

void main() {
  test(
    'Home and Toko load the complete local editorial catalog across pages',
    () async {
      final service = SupabaseRestService(client: _LocalShopClient());
      addTearDown(service.close);
      final repo = SupabaseCatalogRepository(service: service);
      final catalog = CatalogController(repository: repo);
      addTearDown(catalog.dispose);
      await catalog.initialize();
      expect(catalog.errorMessage, isNull);
      expect(catalog.hasMore, isTrue);
      expect(catalog.visibleCollections, hasLength(5));
      expect(
        catalog.homeProducts.where((p) => p.sku?.startsWith('PKG-') == true),
        hasLength(30),
      );
      for (final collection in EditorialCollections.all) {
        final home = catalog.collectionProducts(collection.id);
        expect(home.map((p) => p.sku), collection.skus);
        final page = await repo.fetchPage(
          CatalogQuery(collectionId: collection.id),
        );
        expect(page.products.map((p) => p.sku), collection.skus);
        expect(
          page.products.every((p) => p.category != null && p.isActive),
          isTrue,
        );
        printOnFailure(
          '${collection.id} returned ${page.products.length} products',
        );
      }
      var components = 0;
      for (final kit in catalog.collectionProducts('bundling-pilihan')) {
        expect(kit.isBundle, isTrue);
        final lines = await service.fetchBundleItems(kit.id);
        expect(lines, isNotEmpty);
        for (final line in lines) {
          expect(line.component?.id, line.componentProductId);
          expect(line.component?.isBundle, isFalse);
          expect(line.quantity, greaterThan(0));
        }
        components += lines.length;
      }
      expect(components, 15);
    },
  );
}
