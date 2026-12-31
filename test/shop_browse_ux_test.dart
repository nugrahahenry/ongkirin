import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ongkirin/core/config/supabase_config.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/core/widgets/asset_artwork.dart';
import 'package:ongkirin/data/models/cart_item.dart';
import 'package:ongkirin/data/models/catalog_category.dart';
import 'package:ongkirin/data/models/catalog_page.dart';
import 'package:ongkirin/data/models/catalog_query.dart';
import 'package:ongkirin/data/models/product.dart';
import 'package:ongkirin/data/repositories/catalog_repository.dart';
import 'package:ongkirin/data/services/supabase_rest_service.dart';
import 'package:ongkirin/features/catalog/catalog_controller.dart';
import 'package:ongkirin/features/catalog/catalog_screen.dart';
import 'package:ongkirin/features/commerce/commerce_controller.dart';
import 'package:ongkirin/features/home/home_landing_screen.dart';

class _Catalog implements CatalogRepository {
  List<Product> items = [];
  @override
  Future<List<CatalogCategory>> fetchCategories() async => const [];
  @override
  Future<CatalogPage> fetchPage(
    CatalogQuery query, {
    String? cursor,
    bool refresh = false,
  }) async => CatalogDiscovery.discover(
    source: items,
    query: query,
    sourceComplete: true,
    fetchedAt: DateTime.utc(2026),
    cursor: cursor,
    pageSize: 1,
  );
}

Product _sku(String id, {bool active = true}) => Product(
  id: id,
  sku: id,
  name: id,
  slug: id,
  description: '',
  price: 100,
  stock: 3,
  imageUrl: null,
  isActive: active,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('only the matching public gallery cover is shared with the cart', () {
    const origin = 'http://127.0.0.1:56821';
    const cover = '$origin/storage/v1/object/public/products/cover.webp';
    final row = <String, dynamic>{
      'id': 'item',
      'product_images': [
        {'product_id': 'item', 'image_url': cover},
      ],
    };
    Product parse() => Product.fromJson(row, galleryOrigin: origin);
    expect(parse().imageUrl, cover);
    expect(
      CartItem.fromJson({
        'product': row,
      }, galleryOrigin: origin).product?.imageUrl,
      cover,
    );
    expect(Product.fromJson(row).imageUrl, isNull);
    row['image_url'] = 'https://example.invalid/primary.webp';
    expect(parse().imageUrl, row['image_url']);
    row['image_url'] = ' ';
    row['id'] = 'other';
    expect(parse().imageUrl, isNull);
    row['id'] = 'item';
    for (final image in [
      null,
      'file:///private',
      '$cover?token=value',
      'https://example.invalid/storage/v1/object/public/photo.webp',
      '$origin/storage/v1/object/sign/private/image.webp',
    ]) {
      row['product_images'] = [
        {'product_id': 'item', 'image_url': image},
      ];
      expect(parse().imageUrl, isNull);
    }
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'Home separates editorial kit artwork from real products at ${scale}x',
      (tester) async {
        tester.view.physicalSize = Size(scale == 1 ? 390 : 320, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final source = _Catalog()
          ..items = [
            _sku('PKG-019'),
            for (final (sku, slug, name) in [
              ('PKG-028', 'seller-starter-kit', 'Seller Starter Kit'),
              ('PKG-029', 'safe-shipping-kit', 'Safe Shipping Kit'),
              ('PKG-030', 'special-gift-kit', 'Changed by operator'),
            ])
              Product(
                id: sku,
                sku: sku,
                slug: slug,
                name: name,
                description: '',
                price: 100,
                stock: 1,
                imageUrl: null,
                isActive: true,
                isDemo: true,
                isBundle: true,
              ),
          ];
        final controller = CatalogController(repository: source);
        final service = SupabaseRestService();
        final commerce = CommerceController(service: service);
        addTearDown(controller.dispose);
        addTearDown(service.close);
        addTearDown(commerce.dispose);
        await controller.initialize();
        String? collection;
        Product? opened;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: HomeLandingScreen(
                catalogController: controller,
                commerceController: commerce,
                onOpenCommerce: (value) => collection = value,
                onOpenAccount: () {},
                onOpenProduct: (value) => opened = value,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final scroll = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('Seller Starter Kit'),
          190,
          scrollable: scroll,
        );
        await tester.pumpAndSettle();
        final cards = tester
            .widgetList<AssetArtwork>(find.byType(AssetArtwork))
            .map((a) => a.assetPath)
            .whereType<String>()
            .where((p) => p.contains('/collection-'));
        expect(
          cards,
          SupabaseConfig.localShop
              ? [
                  'assets/campaigns/collection-seller-starter-kit-512-opt.webp',
                  'assets/campaigns/collection-safe-shipping-kit-512-opt.webp',
                ]
              : isEmpty,
        );
        expect(
          find.text('Ilustrasi paket'),
          findsNWidgets(SupabaseConfig.localShop ? 2 : 0),
        );
        await tester.tap(find.text('Seller Starter Kit'));
        expect(opened?.sku, 'PKG-028');
        expect(opened?.imageUrl, isNull);
        await tester.scrollUntilVisible(
          find.text('Produk unggulan'),
          160,
          scrollable: scroll,
        );
        await tester.ensureVisible(find.text('Lihat semua').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lihat semua').last);
        expect(collection, 'produk-unggulan');
        expect(tester.takeException(), isNull);
      },
    );
  }
  test(
    'catalog never sends a stale bearer while restoring an expired buyer',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'supabase_access_token': 'expired',
        'supabase_refresh_token': 'refresh-fixture',
        'supabase_user_id': 'shopper',
        'supabase_expires_at': DateTime.utc(2020).toIso8601String(),
      });
      final started = Completer<void>();
      final pending = Completer<http.Response>();
      final auth = <String?>[];
      final service = SupabaseRestService(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/auth/v1/token')) {
            started.complete();
            return pending.future;
          }
          auth.add(request.headers['authorization']);
          return http.Response('[]', 200);
        }),
      );
      addTearDown(service.close);
      final restore = service.restoreSession();
      if (!SupabaseConfig.isConfigured) {
        await restore;
        expect(service.session, isNull);
        return;
      }
      await started.future.timeout(const Duration(seconds: 2));
      expect(service.isSignedIn, isFalse);
      await service.fetchProducts();
      pending.complete(
        http.Response(
          jsonEncode({
            'user_id': 'shopper',
            'access_token': 'fresh',
            'refresh_token': 'next-fixture',
          }),
          200,
        ),
      );
      await restore;
      await service.fetchProducts();
      expect(auth, [null, 'Bearer fresh']);
      expect(service.session?.userId, 'shopper');
    },
  );
  for (final expired in [false, true]) {
    test('Stored session notifies cart listeners, expired=$expired', () async {
      FlutterSecureStorage.setMockInitialValues({
        'supabase_access_token': 'fixture',
        'supabase_user_id': 'shopper',
        'supabase_expires_at': DateTime.now()
            .toUtc()
            .add(Duration(days: expired ? -1 : 1))
            .toIso8601String(),
      });
      final service = SupabaseRestService();
      addTearDown(service.close);
      final seen = service.sessionChanges.first;
      await service.restoreSession();
      expect(
        (await seen.timeout(const Duration(seconds: 2)))?.userId,
        expired ? isNull : 'shopper',
      );
      expect(service.isSignedIn, !expired);
    });
  }
  test(
    'Home collections span pages, exclude inactive products and survive filtering',
    () async {
      final source = _Catalog()
        ..items = [
          _sku('OKR-1'),
          _sku('PKG-019'),
          _sku('PKG-027', active: false),
        ];
      final controller = CatalogController(repository: source);
      addTearDown(controller.dispose);
      await controller.initialize();
      expect(controller.products, hasLength(1));
      expect(
        controller.visibleCollections.map((e) => e.id),
        contains('seller-essentials'),
      );
      expect(controller.collectionProducts('koleksi-hadiah'), isEmpty);
      await controller.load(nextQuery: const CatalogQuery(query: 'OKR'));
      expect(controller.collectionProducts('seller-essentials'), hasLength(1));
      source.items = [_sku('OKR-1')];
      await controller.load(refresh: true);
      expect(controller.visibleCollections, isEmpty);
    },
  );
  testWidgets(
    'Store without curated matches has no empty promotions and can clear category',
    (tester) async {
      final source = _Catalog()..items = [_sku('OKR-1')];
      final controller = CatalogController(repository: source);
      final service = SupabaseRestService();
      final commerce = CommerceController(service: service);
      addTearDown(controller.dispose);
      addTearDown(service.close);
      addTearDown(commerce.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CatalogScreen(
            catalogController: controller,
            commerceController: commerce,
            onOpenProduct: (_) {},
            onOpenAccount: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pilihan untuk kebutuhanmu'), findsNothing);
      await tester.tap(find.text('Jelajahi produk'));
      await tester.pumpAndSettle();
      expect(find.text('OKR-1'), findsOneWidget);
      await controller.load(
        nextQuery: const CatalogQuery(categorySlug: 'empty'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Belum ada produk aktif yang tersedia.'), findsNothing);
      final reset = find.text('Lihat semua produk');
      await Scrollable.ensureVisible(tester.element(reset), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(reset);
      await tester.pumpAndSettle();
      expect(controller.query, const CatalogQuery());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Mobile store brings products within reach and opens the chosen collection',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final source = _Catalog()
        ..items = [
          for (final sku in ['PKG-019', 'PKG-023', 'PKG-028', 'PKG-001'])
            _sku(sku),
        ];
      final controller = CatalogController(repository: source);
      final service = SupabaseRestService();
      final commerce = CommerceController(service: service);
      addTearDown(controller.dispose);
      addTearDown(service.close);
      addTearDown(commerce.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CatalogScreen(
            catalogController: controller,
            commerceController: commerce,
            onOpenAccount: () {},
            onOpenProduct: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final gift = find.text('Koleksi Hadiah');
      await tester.scrollUntilVisible(
        gift,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(gift).dy,
        tester.getTopLeft(find.text('Seller Essentials')).dy,
      );
      await tester.tap(gift);
      await tester.pumpAndSettle();
      expect(controller.query.collectionId, 'koleksi-hadiah');
      expect(controller.products.single.sku, 'PKG-023');
      await tester.enterText(find.byType(TextField), 'tali');
      await tester.pump();
      await tester.tap(find.byTooltip('Hapus pencarian'));
      await tester.pumpAndSettle();
      expect(controller.query.query, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
