import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/core/theme/app_theme.dart';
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

void main() {
  testWidgets('Home landing renders public content at compact width', (
    tester,
  ) async {
    final catalog = CatalogController(repository: _FixtureCatalogRepository());
    final service = SupabaseRestService();
    final commerce = CommerceController(service: service);
    addTearDown(() {
      catalog.dispose();
      commerce.dispose();
      service.close();
    });

    await tester.binding.setSurfaceSize(const Size(390, 844));
    await catalog.initialize();
    expect(catalog.categories, hasLength(1));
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
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();

    expect(find.text('Kemas. Kirim. Tenang.'), findsOneWidget);
    expect(catalog.categories, hasLength(1));
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('Toko renders guest gate and adapts to tablet width', (
    tester,
  ) async {
    final catalog = CatalogController(repository: _FixtureCatalogRepository());
    final service = SupabaseRestService();
    final commerce = CommerceController(service: service);
    addTearDown(() {
      catalog.dispose();
      commerce.dispose();
      service.close();
    });

    await tester.binding.setSurfaceSize(const Size(768, 844));
    await catalog.initialize();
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

    expect(find.text('Bikin setiap paket lebih berarti'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Masuk untuk beli'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Masuk untuk beli'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });
}

class _FixtureCatalogRepository implements CatalogRepository {
  final _category = const CatalogCategory(
    id: 'kemasan',
    slug: 'kemasan',
    name: 'Kemasan',
    sortOrder: 1,
    isActive: true,
  );

  @override
  Future<CatalogPage> fetchPage(
    CatalogQuery query, {
    String? cursor,
    bool refresh = false,
  }) async {
    final product = Product(
      id: 'PKG-001',
      name: 'Kardus S',
      slug: 'kardus-s',
      description: '',
      price: 3500,
      stock: 40,
      imageUrl: null,
      isActive: true,
      sku: 'PKG-001',
      categoryId: _category.id,
      category: _category,
    );
    return CatalogPage(
      products: [product],
      total: 1,
      nextCursor: null,
      isComplete: true,
      fetchedAt: DateTime.utc(2026, 12, 20),
    );
  }

  @override
  Future<List<CatalogCategory>> fetchCategories() async => [_category];
}
