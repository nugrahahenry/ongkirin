import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/data/models/catalog_category.dart';
import 'package:ongkirin/data/models/catalog_page.dart';
import 'package:ongkirin/data/models/catalog_query.dart';
import 'package:ongkirin/data/models/product.dart';
import 'package:ongkirin/data/repositories/catalog_repository.dart';

void main() {
  final products = _fixtureProducts();

  CatalogPage discover(CatalogQuery query) {
    return CatalogDiscovery.discover(
      source: products,
      query: query,
      sourceComplete: true,
      fetchedAt: DateTime.utc(2026, 12, 20),
      pageSize: 50,
    );
  }

  test('reference fixture has 30 unique SKUs and 880 units', () {
    expect(products, hasLength(30));
    expect(products.map((product) => product.sku).toSet(), hasLength(30));
    expect(products.fold<int>(0, (sum, product) => sum + product.stock), 880);
  });

  test('category, search, and SKU matching are deterministic', () {
    expect(
      _skus(discover(const CatalogQuery(categorySlug: 'kemasan'))),
      containsAll(<String>[
        'PKG-001',
        'PKG-002',
        'PKG-003',
        'PKG-007',
        'PKG-008',
        'PKG-013',
      ]),
    );
    expect(_skus(discover(const CatalogQuery(query: 'lakban'))), [
      'PKG-004',
      'PKG-005',
    ]);
    expect(_skus(discover(const CatalogQuery(query: '  LAKBAN   BENING '))), [
      'PKG-004',
    ]);
    expect(_skus(discover(const CatalogQuery(query: 'bening lakban'))), [
      'PKG-004',
    ]);
    expect(_skus(discover(const CatalogQuery(query: 'pkg-019'))), ['PKG-019']);
    expect(discover(const CatalogQuery(query: '%')).products, isEmpty);
  });

  test('price bounds, category OR, and scope AND are applied together', () {
    final bounded = _skus(
      discover(
        const CatalogQuery(
          categorySlug: 'kemasan',
          minPrice: 3500,
          maxPrice: 8500,
        ),
      ),
    );
    expect(bounded, hasLength(3));
    expect(bounded, containsAll(['PKG-001', 'PKG-002', 'PKG-008']));
    expect(
      discover(
        const CatalogQuery(categorySlugs: {'kemasan', 'perekat'}),
      ).products,
      hasLength(10),
    );
    expect(
      discover(
        const CatalogQuery(categorySlug: 'kemasan', categorySlugs: {'perekat'}),
      ).products,
      isEmpty,
    );
    expect(discover(const CatalogQuery(minPrice: 0)).products, hasLength(30));
  });

  test('sorts use stable ties and newest is hidden without timestamps', () {
    expect(
      _skus(
        discover(
          const CatalogQuery(query: 'Kardus M', sort: CatalogSort.relevance),
        ),
      ).first,
      'PKG-002',
    );
    expect(
      _skus(
        discover(const CatalogQuery(sort: CatalogSort.priceDescending)),
      ).first,
      'PKG-019',
    );
    expect(
      _skus(
        discover(
          const CatalogQuery(query: 'lakban', sort: CatalogSort.priceAscending),
        ),
      ),
      ['PKG-004', 'PKG-005'],
    );
    expect(
      () => discover(const CatalogQuery(sort: CatalogSort.newest)),
      throwsA(isA<CatalogQueryException>()),
    );
  });

  test('stock-only distinguishes zero and unknown availability', () {
    final source = [
      products.first.copyWith(),
      Product(
        id: 'zero',
        name: 'Zero stock',
        slug: 'zero-stock',
        description: '',
        price: 100,
        stock: 0,
        imageUrl: null,
        isActive: true,
        sku: 'ZERO',
      ),
      const Product(
        id: 'unknown',
        name: 'Unknown stock',
        slug: 'unknown-stock',
        description: '',
        price: 100,
        stock: 0,
        imageUrl: null,
        isActive: true,
        sku: 'UNKNOWN',
        hasValidStock: false,
      ),
    ];
    final page = CatalogDiscovery.discover(
      source: source,
      query: const CatalogQuery(inStockOnly: true),
      sourceComplete: true,
      fetchedAt: DateTime.utc(2026, 12, 20),
      pageSize: 50,
    );
    expect(_skus(page), ['PKG-001']);
  });

  test('collections resolve live SKU rows and preserve curated order', () {
    final page = discover(const CatalogQuery(collectionId: 'produk-unggulan'));
    expect(_skus(page).take(3), ['PKG-019', 'PKG-023', 'PKG-001']);
    expect(
      _skus(
        discover(
          const CatalogQuery(
            collectionId: 'produk-unggulan',
            sort: CatalogSort.priceAscending,
          ),
        ),
      ).first,
      'PKG-001',
    );
  });

  test('invalid price bounds fail closed', () {
    expect(
      () => discover(const CatalogQuery(minPrice: -1, maxPrice: 10)),
      throwsA(isA<CatalogQueryException>()),
    );
    expect(
      () => discover(const CatalogQuery(minPrice: 100, maxPrice: 10)),
      throwsA(isA<CatalogQueryException>()),
    );
  });
}

List<String> _skus(CatalogPage page) {
  return page.products.map((product) => product.sku!).toList();
}

List<Product> _fixtureProducts() {
  const categories = {
    'Kemasan': 'kemasan',
    'Pelindung': 'pelindung',
    'Perekat': 'perekat',
    'Alat Seller': 'alat-seller',
    'Label & Branding': 'label-branding',
    'Gift & Hampers': 'gift-hampers',
    'Paket Bundling': 'paket-bundling',
  };
  return [
    _product('PKG-001', 'Kardus S', 'Kemasan', 3500, 150, 40, categories),
    _product('PKG-002', 'Kardus M', 'Kemasan', 6000, 250, 30, categories),
    _product('PKG-003', 'Kardus L', 'Kemasan', 10000, 450, 20, categories),
    _product('PKG-004', 'Lakban bening', 'Perekat', 8500, 180, 35, categories),
    _product('PKG-005', 'Lakban cokelat', 'Perekat', 8500, 180, 35, categories),
    _product('PKG-006', 'Bubble wrap', 'Pelindung', 4500, 80, 50, categories),
    _product(
      'PKG-007',
      'Polymailer hitam',
      'Kemasan',
      1500,
      20,
      100,
      categories,
    ),
    _product('PKG-008', 'Bubble mailer', 'Kemasan', 3500, 35, 60, categories),
    _product(
      'PKG-009',
      'Stiker fragile',
      'Label & Branding',
      5000,
      30,
      25,
      categories,
    ),
    _product(
      'PKG-010',
      'Cutter packing',
      'Alat Seller',
      9500,
      60,
      15,
      categories,
    ),
    _product('PKG-011', 'Stretch film', 'Perekat', 24000, 500, 12, categories),
    _product(
      'PKG-012',
      'Honeycomb wrap',
      'Pelindung',
      18000,
      220,
      10,
      categories,
    ),
    _product(
      'PKG-013',
      'Pastel Polymailer Set',
      'Kemasan',
      18000,
      200,
      30,
      categories,
    ),
    _product(
      'PKG-014',
      'Protective Foam Sheet',
      'Pelindung',
      12000,
      120,
      25,
      categories,
    ),
    _product(
      'PKG-015',
      'Kertas cacah kraft',
      'Pelindung',
      8000,
      100,
      35,
      categories,
    ),
    _product(
      'PKG-016',
      'Kraft Paper Tape',
      'Perekat',
      15000,
      160,
      30,
      categories,
    ),
    _product(
      'PKG-017',
      'Easy Tape Dispenser',
      'Alat Seller',
      28000,
      350,
      15,
      categories,
    ),
    _product(
      'PKG-018',
      'Timbangan Paket Digital',
      'Alat Seller',
      89000,
      650,
      10,
      categories,
    ),
    _product(
      'PKG-019',
      'Printer Thermal Mini',
      'Alat Seller',
      349000,
      1100,
      8,
      categories,
    ),
    _product(
      'PKG-020',
      'Thank You Card Set',
      'Label & Branding',
      15000,
      100,
      35,
      categories,
    ),
    _product(
      'PKG-021',
      'Thermal Shipping Label',
      'Label & Branding',
      25000,
      250,
      30,
      categories,
    ),
    _product(
      'PKG-022',
      'Sealing Sticker Set',
      'Label & Branding',
      10000,
      40,
      40,
      categories,
    ),
    _product(
      'PKG-023',
      'Premium Gift Box',
      'Gift & Hampers',
      35000,
      300,
      20,
      categories,
    ),
    _product(
      'PKG-024',
      'Satin Ribbon Set',
      'Gift & Hampers',
      9000,
      50,
      30,
      categories,
    ),
    _product(
      'PKG-025',
      'Pastel Tissue Paper',
      'Gift & Hampers',
      8000,
      80,
      35,
      categories,
    ),
    _product(
      'PKG-026',
      'Premium Paper Bag',
      'Gift & Hampers',
      12000,
      100,
      25,
      categories,
    ),
    _product(
      'PKG-027',
      'Greeting Card Set',
      'Gift & Hampers',
      5000,
      25,
      40,
      categories,
    ),
    _product(
      'PKG-028',
      'Seller Starter Kit',
      'Paket Bundling',
      99000,
      2560,
      10,
      categories,
    ),
    _product(
      'PKG-029',
      'Safe Shipping Kit',
      'Paket Bundling',
      49000,
      1170,
      15,
      categories,
    ),
    _product(
      'PKG-030',
      'Special Gift Kit',
      'Paket Bundling',
      59000,
      555,
      15,
      categories,
    ),
  ];
}

Product _product(
  String sku,
  String name,
  String categoryName,
  int price,
  int weight,
  int stock,
  Map<String, String> categories,
) {
  final slug = categories[categoryName]!;
  return Product(
    id: sku,
    name: name,
    slug: name.toLowerCase().replaceAll(' ', '-'),
    description: '',
    price: price,
    stock: stock,
    imageUrl: null,
    isActive: true,
    sku: sku,
    categoryId: slug,
    category: CatalogCategory(
      id: slug,
      slug: slug,
      name: categoryName,
      sortOrder: 0,
      isActive: true,
    ),
    weightGrams: weight,
    unitLabel: 'unit',
  );
}
