import 'order_detail.dart';

typedef AdminSnapshot<T> = ({DateTime asOf, T data});

typedef AdminStock = ({String id, int stock, int reserved, String revision});

enum AdminAction { stock, create, edit, visibility }

typedef AdminProductDetails = ({
  String name,
  String description,
  String? categoryId,
  int price,
  int? weight,
  String? unit,
});

typedef AdminEditableProduct = ({
  String id,
  String revision,
  bool active,
  AdminProductDetails details,
});

typedef AdminEditorData = ({
  Map<String, String> categories,
  AdminEditableProduct? product,
});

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

typedef AdminOrderMetrics = ({int? pending, int? flagged});
typedef AdminOrderAmounts = ({
  int subtotal,
  int shipping,
  String? etd,
  DateTime? expiresAt,
});

// Only the A4 display allowlist. Consumer order models include private data.
typedef AdminOrder = ({
  String id,
  String invoice,
  DateTime createdAt,
  OrderStatusKind kind,
  String payment,
  bool flagged,
  int total,
  String? courier,
  String? service,
  AdminOrderAmounts? details,
});

typedef AdminOrderPage = ({List<AdminOrder> items, String? nextCursor});
