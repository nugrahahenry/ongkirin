typedef AdminSnapshot<T> = ({DateTime asOf, T data});

typedef AdminOperatorProfile = ({String id, String? fullName});

typedef AdminProductMetrics = ({
  int activeProducts,
  int? lowStock,
  int? lowStockThreshold,
});

typedef AdminCatalogProduct = ({
  String id,
  String slug,
  String? sku,
  String name,
  String description,
  String? categoryId,
  int? price,
  int? weightGrams,
  String? unitLabel,
  int stock,
  int reservedStock,
  int? availableQuantity,
  bool isActive,
  bool isBundle,
  List<String> integrityFlags,
});

typedef AdminCatalogPage = ({
  List<AdminCatalogProduct> items,
  String? nextCursor,
});
