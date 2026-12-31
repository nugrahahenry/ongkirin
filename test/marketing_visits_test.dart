import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/data/models/cart_item.dart';
import 'package:ongkirin/data/models/product.dart';
import 'package:ongkirin/data/models/product_image.dart';
import 'package:ongkirin/data/services/marketing_visits.dart';
import 'package:ongkirin/data/services/supabase_rest_service.dart';
import 'package:ongkirin/features/catalog/product_detail_screen.dart';
import 'package:ongkirin/features/commerce/commerce_controller.dart';

const _id = '00000000-0000-4000-8000-000000000002';

class _Shop extends SupabaseRestService {
  bool fail = false;
  @override
  bool get isSignedIn => true;
  @override
  Future<Product> fetchProductById(String productId) async => const Product(
    id: _id,
    name: 'Kemasan',
    slug: 'kemasan',
    description: '',
    price: 3500,
    stock: 4,
    imageUrl: null,
    isActive: true,
    weightGrams: 25,
    reservedStock: 0,
    hasReservedStockField: true,
  );
  @override
  Future<List<ProductImage>> fetchProductImages(String productId) async => [];
  @override
  Future<List<CartItem>> fetchCart() async => [];
  @override
  Future<void> addToCart({
    required String productId,
    required int quantity,
  }) async {
    if (fail) throw const SupabaseRestException('Tidak tersedia');
  }
}

void main() {
  test(
    'recording is conditional, excludes arbitrary strings and cancels stale work',
    () async {
      final sent = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        sent.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response('{}', 200);
      });
      MarketingVisits events({
        bool enabled = true,
        String origin = MarketingVisits.localOrigin,
        String? token = 'fixture',
      }) => MarketingVisits(
        client: client,
        accessToken: () => token,
        enabled: enabled,
        origin: origin,
      );
      for (final blocked in [
        events(enabled: false),
        events(token: null),
        events(origin: 'https://example.org'),
        events(origin: 'http://127.0.0.1:56821@invalid.org'),
      ]) {
        blocked.openCatalog();
        await blocked.drain();
      }
      final visits = events();
      visits.openCatalog();
      final stale = visits.afterAdd(_id);
      visits.reset();
      stale();
      visits.openCollection('arbitrary text');
      visits.openDetail('arbitrary text');
      await visits.drain();
      expect(sent, isEmpty);
      visits.openCatalog();
      visits.openCollection('saatnya-restock');
      visits.openDetail(_id);
      await visits.drain();
      expect(sent, [
        {'operation': 'CATALOG'},
        {'operation': 'COLLECTION', 'collection': 'saatnya-restock'},
        {'operation': 'DETAIL', 'product_id': _id},
      ]);
    },
  );

  test(
    'a failed cart write emits nothing and telemetry errors never block the cart',
    () async {
      final service = _Shop()..fail = true;
      final visits = MarketingVisits(
        enabled: true,
        origin: MarketingVisits.localOrigin,
        accessToken: () => 'fixture',
        client: MockClient(
          (_) async => throw http.ClientException('Unavailable'),
        ),
      );
      final commerce = CommerceController(service: service, visits: visits);
      await commerce.addProductToCart(productId: _id);
      await visits.drain();
      expect(visits.dropped, 0);
      service.fail = false;
      await commerce.addProductToCart(productId: _id);
      await visits.drain();
      expect(visits.dropped, 1);
      expect(commerce.errorMessage, isNull);
      commerce.dispose();
      service.close();
    },
  );

  testWidgets(
    'detail renders once and a successful add emits only the product reference',
    (tester) async {
      final bodies = <Map<String, dynamic>>[];
      final service = _Shop();
      final visits = MarketingVisits(
        enabled: true,
        origin: MarketingVisits.localOrigin,
        accessToken: () => 'fixture',
        client: MockClient((req) async {
          expect(req.followRedirects, isFalse);
          expect(
            req.url.toString(),
            'http://127.0.0.1:56821/functions/v1/marketing-events-v1',
          );
          bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
          return http.Response('{}', 200);
        }),
      );
      final commerce = CommerceController(service: service, visits: visits);
      addTearDown(commerce.dispose);
      addTearDown(service.close);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ProductDetailScreen(
            productId: _id,
            service: service,
            commerceController: commerce,
            onOpenAccount: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Tambah ke keranjang'));
      await tester.tap(find.text('Tambah ke keranjang'));
      await tester.pumpAndSettle();
      expect(bodies, [
        {'operation': 'DETAIL', 'product_id': _id},
        {'operation': 'CART', 'product_id': _id},
      ]);
    },
  );
}
