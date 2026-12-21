enum CheckoutSource { cart, buyNow }

extension CheckoutSourceWire on CheckoutSource {
  String get wireValue => switch (this) {
    CheckoutSource.cart => 'cart',
    CheckoutSource.buyNow => 'buy_now',
  };
}

class CheckoutV2Line {
  final String productId;
  final int quantity;

  const CheckoutV2Line({required this.productId, required this.quantity});

  List<String> get validationErrors {
    final errors = <String>[];
    if (!_isUuid(productId)) errors.add('Produk checkout belum valid.');
    if (quantity <= 0) errors.add('Jumlah produk harus lebih dari nol.');
    return errors;
  }

  Map<String, dynamic> toJson() => {
    'product_id': productId,
    'quantity': quantity,
  };
}

class CheckoutV2Draft {
  final CheckoutSource source;
  final String addressId;
  final String storeId;
  final List<CheckoutV2Line> lines;
  final String courierCode;
  final String courierService;

  const CheckoutV2Draft({
    required this.source,
    required this.addressId,
    required this.storeId,
    required this.lines,
    required this.courierCode,
    required this.courierService,
  });

  List<String> get validationErrors {
    final errors = [...contextValidationErrors];
    if (courierCode.trim().isEmpty) errors.add('Kurir belum dipilih.');
    if (courierService.trim().isEmpty) {
      errors.add('Layanan kurir belum dipilih.');
    }
    return errors;
  }

  bool get isValid => validationErrors.isEmpty;

  /// Validation required before server-side courier discovery.
  List<String> get contextValidationErrors {
    final errors = <String>[];
    if (!_isUuid(addressId)) errors.add('Alamat pengiriman belum dipilih.');
    if (!_isUuid(storeId)) errors.add('Toko aktif belum dipilih.');
    if (lines.isEmpty) errors.add('Keranjang masih kosong.');
    if (lines.length != lines.map((line) => line.productId).toSet().length) {
      errors.add('Produk yang sama hanya boleh muncul satu kali.');
    }
    for (final line in lines) {
      errors.addAll(line.validationErrors);
    }
    if (source == CheckoutSource.buyNow && lines.length != 1) {
      errors.add('Buy Now hanya boleh berisi satu produk.');
    }
    return errors;
  }

  bool get isContextValid => contextValidationErrors.isEmpty;

  Map<String, dynamic> toJson() => {
    'checkout_source': source.wireValue,
    'address_id': addressId,
    'store_id': storeId,
    'items': lines.map((line) => line.toJson()).toList(growable: false),
    'courier_code': courierCode,
    'courier_service': courierService,
  };
}

class TrustedCourierService {
  final String code;
  final String name;
  final String service;
  final String description;
  final int? cost;
  final String? etd;

  const TrustedCourierService({
    required this.code,
    required this.name,
    required this.service,
    this.description = '',
    this.cost,
    this.etd,
  });

  bool get hasIdentity => code.trim().isNotEmpty && service.trim().isNotEmpty;
}

class CheckoutV2QuoteItem {
  final String productId;
  final String productName;
  final String? sku;
  final int unitPrice;
  final int unitWeightGrams;
  final String? unitLabel;
  final int quantity;
  final int subtotal;

  const CheckoutV2QuoteItem({
    required this.productId,
    required this.productName,
    required this.sku,
    required this.unitPrice,
    required this.unitWeightGrams,
    required this.unitLabel,
    required this.quantity,
    required this.subtotal,
  });

  factory CheckoutV2QuoteItem.fromJson(Map<String, dynamic> json) {
    return CheckoutV2QuoteItem(
      productId: '${json['product_id'] ?? ''}',
      productName: '${json['product_name'] ?? ''}',
      sku: _nullableText(json['sku']),
      unitPrice: _safeNonNegativeInt(json['unit_price']),
      unitWeightGrams: _safePositiveInt(json['unit_weight_grams']),
      unitLabel: _nullableText(json['unit_label']),
      quantity: _safePositiveInt(json['quantity']),
      subtotal: _safeNonNegativeInt(json['subtotal']),
    );
  }
}

class CheckoutV2Quote {
  final String quoteId;
  final CheckoutSource source;
  final DateTime expiresAt;
  final List<CheckoutV2QuoteItem> items;
  final int productWeightGrams;
  final int packingWeightGrams;
  final int weightGrams;
  final String storeId;
  final String storeName;
  final TrustedCourierService courier;
  final int subtotal;
  final int shippingCost;
  final int total;

  const CheckoutV2Quote({
    required this.quoteId,
    required this.source,
    required this.expiresAt,
    required this.items,
    required this.productWeightGrams,
    required this.packingWeightGrams,
    required this.weightGrams,
    required this.storeId,
    required this.storeName,
    required this.courier,
    required this.subtotal,
    required this.shippingCost,
    required this.total,
  });

  factory CheckoutV2Quote.fromJson(Map<String, dynamic> json) {
    final rawSource = '${json['checkout_source'] ?? ''}'.toLowerCase();
    if (rawSource != CheckoutSource.cart.wireValue &&
        rawSource != CheckoutSource.buyNow.wireValue) {
      throw const FormatException('Sumber checkout tidak valid.');
    }
    final source = rawSource == CheckoutSource.buyNow.wireValue
        ? CheckoutSource.buyNow
        : CheckoutSource.cart;
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(CheckoutV2QuoteItem.fromJson)
              .toList(growable: false)
        : const <CheckoutV2QuoteItem>[];
    final rawStore = json['store'];
    final store = rawStore is Map<String, dynamic> ? rawStore : const {};
    final rawCourier = json['courier'];
    final courier = rawCourier is Map<String, dynamic>
        ? rawCourier
        : const <String, dynamic>{};
    final expiresAt = _parseUtcTimestamp(json['expires_at']);
    final quoteId = '${json['quote_id'] ?? ''}'.trim();
    final storeId = '${store['id'] ?? ''}'.trim();
    if (expiresAt == null ||
        !_isUuid(quoteId) ||
        !_isUuid(storeId) ||
        items.isEmpty ||
        items.any((item) => !_isValidQuoteItem(item)) ||
        !_isValidCourier(courier)) {
      throw const FormatException(
        'Quote checkout tidak lengkap atau tidak valid.',
      );
    }
    final subtotal = _safeNonNegativeInt(json['subtotal']);
    final shippingCost = _safeNonNegativeInt(json['shipping_cost']);
    final total = _safeNonNegativeInt(json['total']);
    final productWeightGrams = _safePositiveInt(json['product_weight_grams']);
    final packingWeightGrams = _safeNonNegativeInt(
      json['packing_weight_grams'],
    );
    final weightGrams = _safePositiveInt(json['weight_grams']);
    final itemSubtotal = items.fold<int>(0, (sum, item) => sum + item.subtotal);
    if (total != subtotal + shippingCost ||
        itemSubtotal != subtotal ||
        weightGrams != productWeightGrams + packingWeightGrams) {
      throw const FormatException('Total quote checkout tidak konsisten.');
    }
    return CheckoutV2Quote(
      quoteId: quoteId,
      source: source,
      expiresAt: expiresAt,
      items: items,
      productWeightGrams: productWeightGrams,
      packingWeightGrams: packingWeightGrams,
      weightGrams: weightGrams,
      storeId: storeId,
      storeName: '${store['name'] ?? ''}',
      courier: TrustedCourierService(
        code: '${courier['code']}',
        name: '${courier['name'] ?? ''}',
        service: '${courier['service']}',
        description: '${courier['description'] ?? ''}',
        cost: _safeNonNegativeInt(courier['cost']),
        etd: _nullableText(courier['etd']),
      ),
      subtotal: subtotal,
      shippingCost: shippingCost,
      total: total,
    );
  }

  bool get isExpired => DateTime.now().toUtc().isAfter(expiresAt);

  bool matches(CheckoutV2Draft draft) {
    return draft.isValid &&
        draft.source == source &&
        draft.addressId.trim().isNotEmpty &&
        draft.storeId == storeId &&
        draft.courierCode.toLowerCase() == courier.code.toLowerCase() &&
        draft.courierService.toLowerCase() == courier.service.toLowerCase() &&
        items.length == draft.lines.length &&
        draft.lines.every(
          (line) => items.any(
            (item) =>
                item.productId == line.productId &&
                item.quantity == line.quantity,
          ),
        );
  }
}

bool _isUuid(String value) {
  return RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
  ).hasMatch(value.trim());
}

bool _isValidCourier(Map<String, dynamic> json) {
  return '${json['code'] ?? ''}'.trim().isNotEmpty &&
      '${json['service'] ?? ''}'.trim().isNotEmpty &&
      _safePositiveInt(json['cost']) > 0;
}

bool _isValidQuoteItem(CheckoutV2QuoteItem item) {
  if (!_isUuid(item.productId) || item.productName.trim().isEmpty) return false;
  if (item.unitPrice <= 0 ||
      item.unitWeightGrams <= 0 ||
      item.quantity <= 0 ||
      item.subtotal <= 0) {
    return false;
  }
  return item.subtotal == item.unitPrice * item.quantity;
}

DateTime? _parseUtcTimestamp(dynamic value) {
  final text = '$value'.trim();
  if (value == null || !RegExp(r'(Z|[+-][0-9]{2}:[0-9]{2})$').hasMatch(text)) {
    return null;
  }
  return DateTime.tryParse(text)?.toUtc();
}

String? _nullableText(dynamic value) {
  final text = '$value'.trim();
  return value == null || text.isEmpty ? null : text;
}

int _safePositiveInt(dynamic value) {
  final parsed = _safeNonNegativeInt(value);
  return parsed > 0 ? parsed : 0;
}

int _safeNonNegativeInt(dynamic value) {
  if (value is num && value.isFinite && value >= 0 && value == value.toInt()) {
    return value.toInt();
  }
  final parsed = int.tryParse('$value');
  return parsed != null && parsed >= 0 ? parsed : 0;
}
