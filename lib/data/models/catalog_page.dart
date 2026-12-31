import 'product.dart';

class CatalogRemotePage {
  final List<Product> products;
  final int? total;
  final bool isComplete;
  final bool extendedSchema;
  final DateTime fetchedAt;

  const CatalogRemotePage({
    required this.products,
    required this.total,
    required this.isComplete,
    required this.extendedSchema,
    required this.fetchedAt,
  });
}

class CatalogPage {
  // Editorial slots use active SKUs across pages, independent of the shop filter.
  final List<Product>? activeCatalog;
  final List<Product> products;
  final int? total;
  final String? nextCursor;
  final bool isComplete;
  final DateTime fetchedAt;

  const CatalogPage({
    this.activeCatalog,
    required this.products,
    required this.total,
    required this.nextCursor,
    required this.isComplete,
    required this.fetchedAt,
  });
}

class EditorialCollection {
  final String id;
  final String title;
  final List<String> skus;

  const EditorialCollection({
    required this.id,
    required this.title,
    required this.skus,
  });
}

abstract final class EditorialCollections {
  static const all = <EditorialCollection>[
    EditorialCollection(
      id: 'seller-essentials',
      title: 'Seller Essentials',
      skus: ['PKG-019', 'PKG-018', 'PKG-021', 'PKG-017', 'PKG-010', 'PKG-020'],
    ),
    EditorialCollection(
      id: 'koleksi-hadiah',
      title: 'Koleksi Hadiah',
      skus: ['PKG-023', 'PKG-024', 'PKG-025', 'PKG-026', 'PKG-027'],
    ),
    EditorialCollection(
      id: 'bundling-pilihan',
      title: 'Bundling Pilihan',
      skus: ['PKG-028', 'PKG-029', 'PKG-030'],
    ),
    EditorialCollection(
      id: 'saatnya-restock',
      title: 'Saatnya Restock',
      skus: [
        'PKG-001',
        'PKG-002',
        'PKG-003',
        'PKG-004',
        'PKG-005',
        'PKG-006',
        'PKG-007',
        'PKG-008',
        'PKG-021',
      ],
    ),
    EditorialCollection(
      id: 'produk-unggulan',
      title: 'Produk Unggulan',
      skus: ['PKG-019', 'PKG-023', 'PKG-001', 'PKG-006', 'PKG-005', 'PKG-018'],
    ),
  ];

  static EditorialCollection? byId(String? id) {
    for (final collection in all) {
      if (collection.id == id) return collection;
    }
    return null;
  }
}
