import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/core/widgets/ongkirin_components.dart';
import 'package:ongkirin/data/models/catalog_category.dart';
import 'package:ongkirin/data/models/catalog_page.dart';
import 'package:ongkirin/data/models/catalog_query.dart';
import 'package:ongkirin/data/models/product.dart';
import 'package:ongkirin/data/repositories/catalog_repository.dart';
import 'package:ongkirin/data/services/supabase_rest_service.dart';
import 'package:ongkirin/features/catalog/catalog_controller.dart';
import 'package:ongkirin/features/catalog/catalog_product_card.dart';
import 'package:ongkirin/features/catalog/catalog_screen.dart';
import 'package:ongkirin/features/commerce/commerce_controller.dart';
import 'package:ongkirin/features/home/home_landing_screen.dart';

void main() {
  const widths = <double>[320, 390, 430, 768, 1440];
  const scales = <double>[1.0, 1.5, 2.0];

  group('HomeLandingScreen responsive matrix', () {
    for (final width in widths) {
      for (final scale in scales) {
        testWidgets(
          'no overflow at ${width.toInt()}dp / ${(scale * 100).toInt()}%',
          (tester) async {
            final catalog = CatalogController(
              repository: _MultiItemCatalogRepository(),
            );
            final service = SupabaseRestService();
            final commerce = CommerceController(service: service);
            addTearDown(() {
              catalog.dispose();
              commerce.dispose();
              service.close();
            });

            await catalog.initialize();
            await tester.binding.setSurfaceSize(Size(width, 900));
            addTearDown(() => tester.binding.setSurfaceSize(null));

            await tester.pumpWidget(
              MaterialApp(
                theme: AppTheme.light,
                home: MediaQuery(
                  data: MediaQueryData(
                    size: Size(width, 900),
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: HomeLandingScreen(
                    catalogController: catalog,
                    commerceController: commerce,
                    onOpenCommerce: (_) {},
                    onOpenAccount: () {},
                    onOpenProduct: (_) {},
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('Kemas. Kirim. Tenang.'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('renders 4 Home categories per row at 390dp / 100%', (
      tester,
    ) async {
      final catalog = CatalogController(
        repository: _MultiItemCatalogRepository(),
      );
      final service = SupabaseRestService();
      final commerce = CommerceController(service: service);
      addTearDown(() {
        catalog.dispose();
        commerce.dispose();
        service.close();
      });

      await catalog.initialize();
      await tester.binding.setSurfaceSize(const Size(390, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: HomeLandingScreen(
            catalogController: catalog,
            commerceController: commerce,
            onOpenCommerce: (_) {},
            onOpenAccount: () {},
            onOpenProduct: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final packagingTop = tester.getTopLeft(find.text('Kemasan')).dy;
      final protectionTop = tester.getTopLeft(find.text('Pelindung')).dy;
      final adhesivesTop = tester.getTopLeft(find.text('Perekat')).dy;
      final toolsTop = tester.getTopLeft(find.text('Alat Seller')).dy;
      expect((packagingTop - protectionTop).abs(), lessThan(4));
      expect((protectionTop - adhesivesTop).abs(), lessThan(4));
      expect((adhesivesTop - toolsTop).abs(), lessThan(4));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Home search bar submits typed query and quick chip', (
      tester,
    ) async {
      final catalog = CatalogController(
        repository: _MultiItemCatalogRepository(),
      );
      final service = SupabaseRestService();
      final commerce = CommerceController(service: service);
      final submitted = <String>[];
      addTearDown(() {
        catalog.dispose();
        commerce.dispose();
        service.close();
      });

      await catalog.initialize();
      await tester.binding.setSurfaceSize(const Size(390, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: HomeLandingScreen(
            catalogController: catalog,
            commerceController: commerce,
            onOpenCommerce: (_) {},
            onSearchCommerce: submitted.add,
            onOpenAccount: () {},
            onOpenProduct: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '  lakban bening  ');
      await tester.pumpAndSettle();
      expect(find.text('Kardus'), findsOneWidget);

      await tester.tap(find.text('Cari'));
      await tester.pumpAndSettle();
      expect(submitted, ['lakban bening']);

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kardus'));
      await tester.pumpAndSettle();
      expect(submitted, ['lakban bening', 'Kardus']);
      expect(tester.takeException(), isNull);
    });
  });

  group('CatalogScreen responsive matrix and column rules', () {
    for (final width in widths) {
      for (final scale in scales) {
        testWidgets(
          'no overflow at ${width.toInt()}dp / ${(scale * 100).toInt()}%',
          (tester) async {
            final catalog = CatalogController(
              repository: _MultiItemCatalogRepository(),
            );
            final service = SupabaseRestService();
            final commerce = CommerceController(service: service);
            addTearDown(() {
              catalog.dispose();
              commerce.dispose();
              service.close();
            });

            await catalog.initialize();
            await tester.binding.setSurfaceSize(Size(width, 900));
            addTearDown(() => tester.binding.setSurfaceSize(null));

            await tester.pumpWidget(
              MaterialApp(
                theme: AppTheme.light,
                home: MediaQuery(
                  data: MediaQueryData(
                    size: Size(width, 900),
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: CatalogScreen(
                    catalogController: catalog,
                    commerceController: commerce,
                    onOpenAccount: () {},
                    onOpenProduct: (_) {},
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(
              find.text('Bikin setiap paket lebih berarti'),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('shows 2 columns at 390dp, 3 at 768dp, 4 at 1440dp', (
      tester,
    ) async {
      final expectedByWidth = <double, int>{390: 2, 768: 3, 1440: 4};
      for (final entry in expectedByWidth.entries) {
        final catalog = CatalogController(
          repository: _MultiItemCatalogRepository(),
        );
        final service = SupabaseRestService();
        final commerce = CommerceController(service: service);
        await catalog.initialize();
        await tester.binding.setSurfaceSize(Size(entry.key, 1200));

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: CatalogScreen(
              catalogController: catalog,
              commerceController: commerce,
              onOpenAccount: () {},
              onOpenProduct: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final verticalScrollable = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        );
        for (
          var i = 0;
          i < 12 &&
              find.byType(CatalogProductCard).evaluate().length < entry.value;
          i++
        ) {
          await tester.drag(verticalScrollable.first, const Offset(0, -400));
          await tester.pumpAndSettle();
        }
        final cards = find.byType(CatalogProductCard);
        expect(cards, findsAtLeastNWidgets(entry.value));
        final firstTop = tester.getTopLeft(cards.first).dy;
        var sameRowCount = 0;
        for (var i = 0; i < entry.value; i++) {
          if ((tester.getTopLeft(cards.at(i)).dy - firstTop).abs() < 4) {
            sameRowCount++;
          }
        }
        expect(
          sameRowCount,
          entry.value,
          reason: 'Expected ${entry.value} columns at ${entry.key}dp',
        );

        catalog.dispose();
        commerce.dispose();
        service.close();
      }
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('collapses product grid to 1 column at 390dp / 200%', (
      tester,
    ) async {
      final catalog = CatalogController(
        repository: _MultiItemCatalogRepository(),
      );
      final service = SupabaseRestService();
      final commerce = CommerceController(service: service);
      addTearDown(() {
        catalog.dispose();
        commerce.dispose();
        service.close();
      });

      await catalog.initialize();
      await tester.binding.setSurfaceSize(const Size(390, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 1400),
              textScaler: TextScaler.linear(2.0),
            ),
            child: CatalogScreen(
              catalogController: catalog,
              commerceController: commerce,
              onOpenAccount: () {},
              onOpenProduct: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final verticalScrollable = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      for (
        var i = 0;
        i < 15 && find.byType(CatalogProductCard).evaluate().isEmpty;
        i++
      ) {
        await tester.drag(verticalScrollable.first, const Offset(0, -450));
        await tester.pumpAndSettle();
      }
      await tester.pumpAndSettle();

      final cards = find.byType(CatalogProductCard);
      expect(cards, findsAtLeastNWidgets(1));
      if (cards.evaluate().length >= 2) {
        final firstLeft = tester.getTopLeft(cards.at(0)).dx;
        final secondLeft = tester.getTopLeft(cards.at(1)).dx;
        expect((firstLeft - secondLeft).abs(), lessThan(4));
      } else {
        final cardWidth = tester.getSize(cards.first).width;
        expect(cardWidth, greaterThan(340));
      }
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('shared OrderStatusChip and PrimaryAction handle 200% scale', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 600),
            textScaler: TextScaler.linear(2.0),
          ),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const OrderStatusChip(
                    status: 'processing',
                    paymentStatus: 'paid',
                  ),
                  const SizedBox(height: 16),
                  PrimaryAction(
                    label: 'Lanjut ke konfirmasi pembayaran',
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

class _MultiItemCatalogRepository implements CatalogRepository {
  static const _categories = <CatalogCategory>[
    CatalogCategory(
      id: 'kemasan',
      slug: 'kemasan',
      name: 'Kemasan',
      sortOrder: 1,
      isActive: true,
    ),
    CatalogCategory(
      id: 'pelindung',
      slug: 'pelindung',
      name: 'Pelindung',
      sortOrder: 2,
      isActive: true,
    ),
    CatalogCategory(
      id: 'perekat',
      slug: 'perekat',
      name: 'Perekat',
      sortOrder: 3,
      isActive: true,
    ),
    CatalogCategory(
      id: 'alat-seller',
      slug: 'alat-seller',
      name: 'Alat Seller',
      sortOrder: 4,
      isActive: true,
    ),
    CatalogCategory(
      id: 'label-branding',
      slug: 'label-branding',
      name: 'Label & Branding',
      sortOrder: 5,
      isActive: true,
    ),
    CatalogCategory(
      id: 'gift-hampers',
      slug: 'gift-hampers',
      name: 'Gift & Hampers',
      sortOrder: 6,
      isActive: true,
    ),
    CatalogCategory(
      id: 'paket-bundling',
      slug: 'paket-bundling',
      name: 'Paket Bundling',
      sortOrder: 7,
      isActive: true,
    ),
  ];

  static final _products = <Product>[
    Product(
      id: 'PKG-001',
      name: 'Kardus S',
      slug: 'kardus-s',
      description: 'Fixture item',
      price: 3500,
      stock: 40,
      imageUrl: null,
      isActive: true,
      sku: 'PKG-001',
      categoryId: 'kemasan',
      category: _categories[0],
      weightGrams: 150,
    ),
    Product(
      id: 'PKG-002',
      name: 'Kardus M',
      slug: 'kardus-m',
      description: 'Fixture item',
      price: 6000,
      stock: 30,
      imageUrl: null,
      isActive: true,
      sku: 'PKG-002',
      categoryId: 'kemasan',
      category: _categories[0],
      weightGrams: 250,
    ),
    Product(
      id: 'PKG-019',
      name: 'Printer Thermal Mini',
      slug: 'printer-thermal-mini',
      description: 'Fixture item',
      price: 349000,
      stock: 8,
      imageUrl: null,
      isActive: true,
      sku: 'PKG-019',
      categoryId: 'alat-seller',
      category: _categories[3],
      weightGrams: 1100,
    ),
    Product(
      id: 'PKG-023',
      name: 'Premium Gift Box',
      slug: 'premium-gift-box',
      description: 'Fixture item',
      price: 35000,
      stock: 20,
      imageUrl: null,
      isActive: true,
      sku: 'PKG-023',
      categoryId: 'gift-hampers',
      category: _categories[5],
      weightGrams: 300,
    ),
    Product(
      id: 'PKG-028',
      name: 'Seller Starter Kit',
      slug: 'seller-starter-kit',
      description: 'Fixture item',
      price: 99000,
      stock: 10,
      imageUrl: null,
      isActive: true,
      sku: 'PKG-028',
      categoryId: 'paket-bundling',
      category: _categories[6],
      weightGrams: 2560,
    ),
  ];

  @override
  Future<CatalogPage> fetchPage(
    CatalogQuery query, {
    String? cursor,
    bool refresh = false,
  }) async {
    return CatalogPage(
      products: _products,
      total: _products.length,
      nextCursor: null,
      isComplete: true,
      fetchedAt: DateTime.utc(2026, 12, 22),
    );
  }

  @override
  Future<List<CatalogCategory>> fetchCategories() async => _categories;
}
