import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../core/config/supabase_config.dart';
import '../models/admin_read.dart';
import '../models/checkout_store.dart';
import '../models/order_detail.dart';
import '../models/supabase_session.dart';
import 'fulfillment_repository.dart';

enum AdminReadFailure implements Exception {
  unavailable,
  authRequired,
  forbidden,
  conflict,
  identityConflict,
  dependencyConflict,
  incompleteProduct,
  notFound,
  invalidRequest,
  rateLimited,
  invalidResponse,
}

enum _Operation {
  capabilities('ADM-CAP', 'own'),
  profile('ADM-PROFILE', 'own'),
  stores('ADM-STORES', 'demo'),
  metrics('ADM-METRICS-P', 'demo', version: 2),
  catalog('ADM-CATALOG-L', 'demo', version: 2),
  covers('ADM-PHOTO-COVERS', 'demo'),
  gallery('ADM-PHOTO-L', 'demo'),
  upload('ADM-PHOTO-ADD', 'demo'),
  replace('ADM-PHOTO-REPLACE', 'demo'),
  reorder('ADM-PHOTO-SORT', 'demo'),
  orderMetrics('ADM-METRICS-O', 'isolated_demo'),
  orderList('ADM-ORDER-L', 'isolated_demo'),
  orderDetail('ADM-ORDER-D', 'isolated_demo'),
  systemAnalytics('ADM-ANALYTICS-SYSTEM', 'isolated_demo'),
  marketingAnalytics('ADM-ANALYTICS-MARKETING', 'isolated_demo'),
  stockSnapshot('ADM-STOCK-GET', 'demo'),
  stock('ADM-STOCK', 'demo'),
  draftForm('ADM-CREATE-GET', 'demo'),
  editForm('ADM-EDIT-GET', 'demo'),
  visibilityForm('ADM-ACTIVE-GET', 'demo'),
  create('ADM-CREATE', 'demo'),
  edit('ADM-EDIT', 'demo'),
  visibility('ADM-ACTIVE', 'demo');

  const _Operation(this.code, this.scope, {this.version = 1});

  final String code;
  final String scope;
  final int version;

  String get route => switch (this) {
    covers || gallery || upload || replace || reorder => 'admin-photos-local',
    orderMetrics || orderList || orderDetail => 'admin-orders-read-v1',
    systemAnalytics || marketingAnalytics => 'admin-analytics-v1',
    stockSnapshot || stock => 'admin-stock-v1',
    metrics || catalog => 'admin-catalog-read-v2',
    capabilities || profile || stores => 'admin-read-v1',
    draftForm ||
    editForm ||
    visibilityForm ||
    create ||
    edit ||
    visibility => 'admin-catalog-write-v1',
  };
}

/// Administrative transport for a disposable Supabase stack on loopback.
/// Every request uses the caller's session and lets the server authorize it.
class AdminReadRepository {
  const AdminReadRepository({
    required http.Client client,
    required SupabaseSession? Function() readSession,
    required Uri origin,
    required String publishableKey,
    bool enabled = false,
  }) : _client = client,
       _readSession = readSession,
       _origin = origin,
       _publishableKey = publishableKey,
       _enabled = enabled;

  final http.Client _client;
  final SupabaseSession? Function() _readSession;
  final Uri _origin;
  final String _publishableKey;
  final bool _enabled;

  bool get photosEnabled =>
      _enabled &&
      SupabaseConfig.localPhotos &&
      _origin.toString() == 'http://127.0.0.1:56821';

  Future<AdminSnapshot<Map<String, String>>> fetchPhotoCovers(
    List<String> ids,
  ) {
    if (!photosEnabled) throw AdminReadFailure.unavailable;
    return _request(_Operation.covers, (data, _) {
      final result = <String, String>{};
      for (final row in _items(data['items'])) {
        final id = _id(row['id']);
        if (!ids.contains(id) || result.containsKey(id)) {
          throw AdminReadFailure.invalidResponse;
        }
        result[id] = _photoUrl(id, row['url']);
      }
      return result;
    }, fields: {'order': ids});
  }

  Future<AdminGallery> fetchGallery(String productId) =>
      _gallery(_Operation.gallery, productId, {});

  Future<AdminGallery> savePhoto(
    AdminGallery current,
    Uint8List bytes,
    String key, {
    String? target,
  }) {
    if (bytes.isEmpty ||
        bytes.length > 384 * 1024 ||
        (target != null && !current.items.any((item) => item.id == target)) ||
        (target == null && current.items.length >= 8)) {
      throw AdminReadFailure.invalidRequest;
    }
    return _gallery(
      target == null ? _Operation.upload : _Operation.replace,
      current.productId,
      {
        'expected_revision': current.revision,
        'idempotency_key': key,
        'photo': base64Encode(bytes),
        'target': ?target,
      },
    );
  }

  Future<AdminGallery> reorderGallery(
    AdminGallery current,
    List<String> order,
    String key,
  ) {
    if (order.length != current.items.length ||
        order.length < 2 ||
        !order.toSet().containsAll(current.items.map((item) => item.id))) {
      throw AdminReadFailure.invalidRequest;
    }
    return _gallery(_Operation.reorder, current.productId, {
      'expected_revision': current.revision,
      'idempotency_key': key,
      'order': order,
    });
  }

  Future<AdminGallery> _gallery(
    _Operation op,
    String productId,
    Map<String, Object> fields,
  ) async {
    if (!photosEnabled) throw AdminReadFailure.unavailable;
    return (await _request<AdminGallery>(op, (data, _) {
      if (_id(data['product_id']) != productId ||
          !(op == _Operation.gallery
              ? data['result'] == 'ready'
              : const {'applied', 'replayed'}.contains(data['result']))) {
        throw AdminReadFailure.invalidResponse;
      }
      final items = <AdminPhoto>[
        for (final row in _items(data['items']))
          (id: _id(row['id']), url: _photoUrl(productId, row['url'])),
      ];
      if (items.length > 8 ||
          items.map((item) => item.id).toSet().length != items.length) {
        throw AdminReadFailure.invalidResponse;
      }
      return (
        productId: productId,
        revision: _revision(data['revision']),
        items: List.unmodifiable(items),
      );
    }, fields: {'id': productId, ...fields})).data;
  }

  String _photoUrl(String id, Object? raw) {
    final url = _text(raw);
    final prefix =
        '${_origin.origin}/storage/v1/object/public/product-photos/$id/';
    if (!url.startsWith(prefix) ||
        !url.endsWith('.jpg') ||
        !_uuid.hasMatch(url.substring(prefix.length, url.length - 4))) {
      throw AdminReadFailure.invalidResponse;
    }
    return url;
  }

  FulfillmentRepository? get fulfillment =>
      _enabled &&
          FulfillmentRepository.featureEnabled &&
          FulfillmentRepository.supportsOrigin(_origin.toString())
      ? FulfillmentRepository(
          client: _client,
          readSession: _readSession,
          origin: _origin.origin,
          operator: true,
        )
      : null;

  static bool supportsLocalConfig(Uri origin, String publishableKey) =>
      origin.scheme == 'http' &&
      origin.host == '127.0.0.1' &&
      origin.userInfo.isEmpty &&
      !origin.hasQuery &&
      !origin.hasFragment &&
      (origin.path.isEmpty || origin.path == '/') &&
      _isPublishable(publishableKey);

  Future<AdminSnapshot<Set<String>>> fetchCapabilities() =>
      _request(_Operation.capabilities, (data, _) {
        if (data['role'] != 'admin') throw AdminReadFailure.invalidResponse;
        return Set.unmodifiable(_strings(data['capabilities']));
      });

  Future<AdminSnapshot<AdminOperatorProfile>> fetchOwnProfile() =>
      _request(_Operation.profile, (data, caller) {
        final id = _id(data['id']);
        if (id != caller || data['role'] != 'admin') {
          throw AdminReadFailure.invalidResponse;
        }
        return (id: id, fullName: _nullableString(_field(data, 'full_name')));
      });

  Future<AdminSnapshot<List<CheckoutStore>>> fetchStores() =>
      _request(_Operation.stores, (data, _) {
        return List.unmodifiable(
          _items(data['items']).map((row) {
            final locationId = _count(row['rajaongkir_location_id']);
            if (locationId == 0) throw AdminReadFailure.invalidResponse;
            return CheckoutStore(
              id: _id(row['id']),
              name: _text(row['name']),
              district: _text(row['district']),
              city: _text(row['city']),
              province: _text(row['province']),
              addressLine: _text(row['address_line']),
              rajaOngkirLocationId: locationId,
              packingWeightGrams: _count(row['packing_weight_grams']),
            );
          }),
        );
      });

  Future<AdminSnapshot<AdminProductMetrics>> fetchProductMetrics() =>
      _request(_Operation.metrics, (data, _) {
        final active = _metric(data['active_products']);
        final lowStock = _metric(data['low_stock']);
        final threshold = _nullableCount(_field(data, 'low_stock_threshold'));
        if (active == null ||
            (lowStock != null && (threshold == null || lowStock > active))) {
          throw AdminReadFailure.invalidResponse;
        }
        return (
          activeProducts: active,
          lowStock: lowStock,
          lowStockThreshold: threshold,
        );
      });

  Future<AdminSnapshot<AdminCatalogPage>> fetchCatalog({
    String? categoryId,
    bool? isActive,
    int limit = 25,
    String? cursor,
  }) async {
    if (limit < 1 ||
        limit > 50 ||
        (categoryId != null && !_uuid.hasMatch(categoryId)) ||
        (cursor != null && (cursor.isEmpty || cursor.length > 11000))) {
      throw AdminReadFailure.invalidRequest;
    }
    return _request(
      _Operation.catalog,
      (data, _) {
        final items = _items(data['items']);
        final next = _nullableString(_field(data, 'next_cursor'));
        if (items.length > limit ||
            (next != null &&
                (next.isEmpty || next.length > 11000 || items.isEmpty))) {
          throw AdminReadFailure.invalidResponse;
        }
        return (
          items: List.unmodifiable(items.map(_product)),
          nextCursor: next,
        );
      },
      fields: {
        'limit': limit,
        'category_id': ?categoryId?.toLowerCase(),
        'is_active': ?isActive,
        'cursor': ?cursor,
      },
    );
  }

  Future<AdminSnapshot<AdminOrderMetrics>> fetchOrderMetrics() => _request(
    _Operation.orderMetrics,
    (data, _) => (
      pending: _metric(data['pending_payment']),
      flagged: _metric(data['fulfillment_review']),
    ),
  );

  Future<AdminSnapshot<AdminOrderPage>> fetchOrders({
    OrderStatusGroup? group,
    String? cursor,
    int limit = 25,
  }) async {
    if (limit < 1 ||
        limit > 50 ||
        (cursor != null && (cursor.isEmpty || cursor.length > 11000))) {
      throw AdminReadFailure.invalidRequest;
    }
    return _request(
      _Operation.orderList,
      (data, _) {
        final items = _items(data['items']).map((row) => _order(row)).toList();
        final next = _nullableString(_field(data, 'next_cursor'));
        if (items.length > limit ||
            items.map((e) => e.id).toSet().length != items.length ||
            (group != null &&
                items.any((e) => orderStatusGroup(e.kind) != group)) ||
            (next != null &&
                (items.length != limit ||
                    next == cursor ||
                    next.isEmpty ||
                    next.length > 11000))) {
          throw AdminReadFailure.invalidResponse;
        }
        return (items: List<AdminOrder>.unmodifiable(items), nextCursor: next);
      },
      fields: {'status_group': ?group?.name, 'cursor': ?cursor, 'limit': limit},
    );
  }

  Future<AdminSnapshot<AdminOrder>> fetchOrderDetail(String id) => _request(
    _Operation.orderDetail,
    (data, _) => _order(data, requestedId: id.toLowerCase()),
    fields: {'id': _id(id)},
  );

  Future<AdminSnapshot<AdminStock>> fetchStock(String id) =>
      _request(_Operation.stockSnapshot, (data, _) {
        if (_id(data['id']) != id) throw AdminReadFailure.invalidResponse;
        final stock = _count(data['stock']);
        final reserved = _count(data['reserved_stock']);
        if (_count(data['available_qty']) != stock - reserved) {
          throw AdminReadFailure.invalidResponse;
        }
        return (
          id: id,
          stock: stock,
          reserved: reserved,
          revision: _revision(data['revision']),
        );
      }, fields: {'id': _id(id)});

  Future<void> adjustStock({
    required AdminStock current,
    required int target,
    required String reason,
    required String key,
  }) async {
    await _request(
      _Operation.stock,
      (data, _) {
        final row = _receipt(data, id: current.id, previous: current.revision);
        if (_count(row['stock']) != target ||
            _count(row['reserved_stock']) != current.reserved ||
            _count(row['available_qty']) != target - current.reserved) {
          throw AdminReadFailure.invalidResponse;
        }
        return true;
      },
      fields: {
        'id': _id(current.id),
        'target_stock': target,
        'reason': reason,
        'expected_revision': current.revision,
        'idempotency_key': _id(key),
      },
    );
  }

  Future<AdminSnapshot<AdminEditorData>> fetchEditor(
    AdminAction action,
    String? id,
  ) {
    final operation = switch (action) {
      AdminAction.create when id == null => _Operation.draftForm,
      AdminAction.edit when id != null => _Operation.editForm,
      AdminAction.visibility when id != null => _Operation.visibilityForm,
      _ => throw AdminReadFailure.invalidRequest,
    };
    return _request(operation, (data, _) {
      final categories = <String, String>{};
      for (final item in _items(data['categories'])) {
        final key = _id(item['id']);
        if (categories.containsKey(key)) throw AdminReadFailure.invalidResponse;
        categories[key] = _text(item['name']);
      }
      final raw = _field(data, 'product');
      AdminEditableProduct? product;
      if (id == null) {
        if (raw != null) throw AdminReadFailure.invalidResponse;
      } else {
        final row = _map(raw);
        if (_id(row['id']) != id) throw AdminReadFailure.invalidResponse;
        final category = _field(row, 'category_id');
        product = (
          id: id,
          active: _bool(row['is_active']),
          revision: _revision(row['revision']),
          details: (
            categoryId: category == null ? null : _id(category),
            name: _text(row['name']),
            description: _string(row['description']),
            price: _count(row['price']),
            weight: _nullableCount(_field(row, 'weight_grams')),
            unit: _nullableString(_field(row, 'unit_label')),
          ),
        );
      }
      return (categories: Map.unmodifiable(categories), product: product);
    }, fields: {if (id != null) 'id': _id(id)});
  }

  Future<void> saveProduct({
    required AdminEditableProduct? current,
    required AdminProductDetails details,
    required String key,
    String? sku,
    String? slug,
  }) {
    final previous = current?.details;
    final fields = <String, Object>{
      if (current == null) ...{'sku': _text(sku), 'slug': _text(slug)},
      if (previous?.name != details.name) 'name': details.name,
      if (previous?.description != details.description)
        'description': details.description,
      if (previous?.price != details.price) 'price': details.price,
      if (previous?.categoryId != details.categoryId)
        'category_id': _id(details.categoryId),
      if (previous?.weight != details.weight)
        'weight_grams': _count(details.weight),
      if (previous?.unit != details.unit) 'unit_label': _text(details.unit),
    };
    return _writeProduct(
      current == null ? _Operation.create : _Operation.edit,
      current,
      key,
      fields,
      current?.active ?? false,
    );
  }

  Future<void> changeVisibility({
    required AdminEditableProduct current,
    required String key,
  }) => _writeProduct(_Operation.visibility, current, key, {
    'is_active': !current.active,
    'reason': current.active ? 'archive' : 'publish',
  }, !current.active);

  Future<void> _writeProduct(
    _Operation operation,
    AdminEditableProduct? current,
    String key,
    Map<String, Object> changes,
    bool expectedActive,
  ) async {
    if (changes.isEmpty) throw AdminReadFailure.invalidRequest;
    await _request(
      operation,
      (data, _) {
        final row = _receipt(
          data,
          id: current?.id,
          previous: current?.revision,
        );
        if (_bool(row['is_active']) != expectedActive) {
          throw AdminReadFailure.invalidResponse;
        }
        return true;
      },
      fields: {
        'idempotency_key': _id(key),
        if (current != null) ...{
          'id': current.id,
          'expected_revision': current.revision,
        },
        ...changes,
      },
    );
  }

  Future<AdminSnapshot<AdminSystemMetrics>> fetchSystemAnalytics(int days) =>
      _analytics(_Operation.systemAnalytics, days, (data, through) {
        int? optional(String key) => _nullableCount(_field(data, key));
        final critical = optional('critical_skus');
        final threshold = optional('threshold');
        final requests = _count(data['admin_samples']);
        final latency = optional('admin_p95_ms');
        final shipments = _count(data['shipping_samples']);
        final timeouts = _count(data['shipping_timeouts']);
        final shippingLatency = optional('shipping_p95_ms');
        if ((critical != null && threshold == null) ||
            timeouts > shipments ||
            (requests == 0 && latency != null) ||
            (shipments == timeouts && shippingLatency != null)) {
          throw AdminReadFailure.invalidResponse;
        }
        return (
          through: through,
          critical: critical,
          threshold: threshold,
          reserved: _count(data['reserved_skus']),
          review: _count(data['fulfillment_review']),
          paid: _count(data['paid']),
          expired: _count(data['expired']),
          requests: requests,
          latency: latency,
          shipments: shipments,
          timeouts: timeouts,
          shippingLatency: shippingLatency,
        );
      });

  Future<AdminSnapshot<AdminMarketingMetrics>> fetchMarketingAnalytics(
    int days,
  ) => _analytics(_Operation.marketingAnalytics, days, (data, through) {
    List<int>? group(String name, int length, [Map<String, dynamic>? source]) {
      final value = _field(source ?? data, name);
      if (value == null) return null;
      if (value is! List || value.length != length) {
        throw AdminReadFailure.invalidResponse;
      }
      final counts = List<int>.unmodifiable(value.map(_count));
      for (var i = 0; i < length; i++) {
        if (counts[i] < 10 ||
            (name != 'collections' &&
                i > 0 &&
                counts[i - 1] - counts[i] < 10)) {
          throw AdminReadFailure.invalidResponse;
        }
      }
      return counts;
    }

    final example = data['scenario'] == null ? null : _map(data['scenario']);
    final sampleFunnel = example == null ? null : group('funnel', 4, example);
    final sampleCollections = example == null
        ? null
        : group('collections', 4, example);
    if (example != null &&
        (sampleFunnel == null || sampleCollections == null)) {
      throw AdminReadFailure.invalidResponse;
    }
    final checkouts = _count(data['checkouts']);
    final converted = _count(data['converted']);
    final paidOrders = _count(data['paid_orders']);
    if (converted > checkouts) throw AdminReadFailure.invalidResponse;

    List<AdminCorridor>? readRoutes(Map<String, dynamic> source) {
      final rows = _field(source, 'corridors');
      if (rows == null) return null;
      if (rows is! List || rows.isEmpty || rows.length > 5) {
        throw AdminReadFailure.invalidResponse;
      }
      final seen = <(String, String, String)>{};
      final routes = <AdminCorridor>[];
      for (final row in rows) {
        if (row is! List ||
            row.length != 4 ||
            _count(row[3]) < 10 ||
            !RegExp(r'^\d{4}$').hasMatch(_text(row[0])) ||
            !RegExp(r'^\d{4}$').hasMatch(_text(row[1])) ||
            !const {
              'jne',
              'jnt',
              'sicepat',
              'pos',
              'tiki',
              'anteraja',
              'wahana',
              'ninja',
              'lion',
              'sap',
              'ide',
              'rex',
            }.contains(row[2])) {
          throw AdminReadFailure.invalidResponse;
        }
        if (!seen.add((_text(row[0]), _text(row[1]), _text(row[2]))) ||
            (routes.isNotEmpty && _count(row[3]) > routes.last.count)) {
          throw AdminReadFailure.invalidResponse;
        }
        routes.add((
          origin: _text(row[0]),
          destination: _text(row[1]),
          courier: _text(row[2]),
          count: _count(row[3]),
        ));
      }
      return List<AdminCorridor>.unmodifiable(routes);
    }

    final routes = readRoutes(data);
    if (routes != null &&
        routes.fold<int>(0, (sum, route) => sum + route.count) > paidOrders) {
      throw AdminReadFailure.invalidResponse;
    }
    final hasCommerce =
        example != null &&
        (example.containsKey('corridors') || example.containsKey('retention'));
    return (
      through: through,
      checkouts: checkouts,
      converted: converted,
      sales: _count(data['sales_idr']),
      paidOrders: paidOrders,
      funnel: group('funnel', 4),
      collections: group('collections', 4),
      scenario: sampleFunnel == null || sampleCollections == null
          ? null
          : (
              funnel: sampleFunnel,
              collections: sampleCollections,
              retention: hasCommerce ? group('retention', 2, example) : null,
              corridors: hasCommerce ? readRoutes(example) : null,
            ),
      retention: group('retention', 2),
      corridors: routes,
    );
  });

  Future<AdminSnapshot<T>> _analytics<T>(
    _Operation operation,
    int days,
    T Function(Map<String, dynamic>, DateTime) read,
  ) async {
    if (!const {7, 30, 90}.contains(days)) {
      throw AdminReadFailure.invalidRequest;
    }
    return _request(operation, (data, _) {
      final day = _text(data['through_day']);
      final through = DateTime.tryParse('${day}T00:00:00Z');
      if (data['window_days'] != days ||
          through == null ||
          through.toIso8601String().split('T').first != day) {
        throw AdminReadFailure.invalidResponse;
      }
      return read(data, through);
    }, fields: {'window_days': days});
  }

  Future<AdminSnapshot<T>> _request<T>(
    _Operation operation,
    T Function(Map<String, dynamic> data, String caller) decode, {
    Map<String, Object> fields = const {},
  }) async {
    final allowed = SupabaseConfig.hostedBuild
        ? SupabaseConfig.hostedAdmin &&
              _origin.toString() == SupabaseConfig.projectUrl &&
              _publishableKey == SupabaseConfig.publishableKey
        : supportsLocalConfig(_origin, _publishableKey);
    if (!_enabled || !allowed) {
      throw AdminReadFailure.unavailable;
    }
    final session = _readSession();
    final userId = session?.userId;
    if (session == null ||
        userId == null ||
        !_uuid.hasMatch(userId) ||
        session.accessToken.trim().isEmpty ||
        session.isExpired) {
      throw AdminReadFailure.authRequired;
    }

    final request =
        http.Request(
            'POST',
            _origin.replace(path: '/functions/v1/${operation.route}'),
          )
          ..followRedirects = false
          ..headers.addAll({
            'apikey': _publishableKey,
            'Authorization': 'Bearer ${session.accessToken}',
            'Content-Type': 'application/json',
          })
          ..body = jsonEncode({'operation': operation.code, ...fields});

    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      throw AdminReadFailure.unavailable;
    }
    final current = _readSession();
    if (current?.userId != userId ||
        current?.accessToken != session.accessToken) {
      throw AdminReadFailure.authRequired;
    }
    if (response.statusCode != 200) {
      if (response.statusCode == 409 || response.statusCode == 422) {
        try {
          final error = jsonDecode(utf8.decode(response.bodyBytes));
          if (error is Map && error['operation'] == operation.code) {
            switch ((response.statusCode, error['code'])) {
              case (409, 'IDENTITY_CONFLICT'):
                throw AdminReadFailure.identityConflict;
              case (409, 'DEPENDENCY_CONFLICT'):
                throw AdminReadFailure.dependencyConflict;
              case (422, 'INCOMPLETE_PRODUCT'):
                throw AdminReadFailure.incompleteProduct;
            }
          }
        } on FormatException {
          // Unstructured errors use the HTTP status below. Never display raw text.
        }
      }
      throw switch (response.statusCode) {
        401 => AdminReadFailure.authRequired,
        403 => AdminReadFailure.forbidden,
        404 => AdminReadFailure.notFound,
        409 => AdminReadFailure.conflict,
        422 => AdminReadFailure.invalidRequest,
        429 => AdminReadFailure.rateLimited,
        _ => AdminReadFailure.unavailable,
      };
    }

    final Map<String, dynamic> envelope;
    try {
      envelope = _map(jsonDecode(utf8.decode(response.bodyBytes)));
    } on FormatException {
      throw AdminReadFailure.invalidResponse;
    }
    final timestamp = envelope['as_of'];
    final asOf = timestamp is String && timestamp.endsWith('Z')
        ? DateTime.tryParse(timestamp)
        : null;
    if (envelope['schema_version'] != operation.version ||
        envelope['operation'] != operation.code ||
        envelope['scope_label'] != operation.scope ||
        envelope['data_status'] != 'ready' ||
        asOf == null) {
      throw AdminReadFailure.invalidResponse;
    }
    return (
      asOf: asOf,
      data: decode(_map(envelope['data']), userId.toLowerCase()),
    );
  }
}

String _revision(Object? raw) {
  final value = _text(raw);
  if (!RegExp(r'^[1-9][0-9]{0,18}$').hasMatch(value)) {
    throw AdminReadFailure.invalidResponse;
  }
  return value;
}

Map<String, dynamic> _receipt(
  Map<String, dynamic> data, {
  String? id,
  String? previous,
}) {
  _id(data['correlation_id']);
  final revision = _revision(data['revision']);
  final row = _map(data['authoritative_row']);
  final actual = _id(row['id']);
  if ((id != null && actual != id) ||
      (previous != null && BigInt.parse(revision) <= BigInt.parse(previous)) ||
      !const {'applied', 'replayed'}.contains(data['outcome'])) {
    throw AdminReadFailure.invalidResponse;
  }
  return row;
}

final _uuid = RegExp(
  r'^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$',
  caseSensitive: false,
);
final _publishable = RegExp(r'^sb_publishable_[A-Za-z0-9_-]+$');

bool _isPublishable(String key) {
  if (key != key.trim()) return false;
  if (_publishable.hasMatch(key)) return true;
  final parts = key.split('.');
  if (parts.length != 3) return false;
  try {
    final claims = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    return claims is Map<String, dynamic> && claims['role'] == 'anon';
  } on FormatException {
    return false;
  }
}

AdminCatalogProduct _product(Map<String, dynamic> row) {
  if (row['is_demo'] != true || _field(row, 'image_url') != null) {
    throw AdminReadFailure.invalidResponse;
  }
  final stock = _int(row['stock']);
  final reserved = _int(row['reserved_stock']);
  final available = _nullableCount(_field(row, 'available_qty'));
  final expected = stock >= 0 && reserved >= 0 && reserved <= stock
      ? stock - reserved
      : null;
  if (available != expected) throw AdminReadFailure.invalidResponse;
  final category = _field(row, 'category_id');
  return (
    id: _id(row['id']),
    slug: _text(row['slug']),
    sku: _nullableString(_field(row, 'sku')),
    name: _text(row['name']),
    description: _string(row['description']),
    categoryId: category == null ? null : _id(category),
    price: _nullableCount(_field(row, 'price')),
    weightGrams: _nullableCount(_field(row, 'weight_grams')),
    unitLabel: _nullableString(_field(row, 'unit_label')),
    stock: stock,
    reservedStock: reserved,
    availableQuantity: available,
    isActive: _bool(row['is_active']),
    isBundle: _bool(row['is_bundle']),
    integrityFlags: List.unmodifiable(_strings(row['integrity_flags'])),
  );
}

DateTime _utc(Object? raw) {
  final text = _text(raw);
  final parsed = DateTime.tryParse(text);
  if (parsed == null || !text.endsWith('Z')) {
    throw AdminReadFailure.invalidResponse;
  }
  return parsed;
}

AdminOrder _order(Map<String, dynamic> row, {String? requestedId}) {
  final id = _id(row['id']);
  final invoice = _text(row['invoice_number']);
  final kind = OrderStatusKind.values
      .where((v) => v.name == row['status_kind'])
      .firstOrNull;
  final payment = _text(row['payment_status']);
  final flagged = _bool(row['fulfillment_review']);
  final total = _count(row['total']);
  if (row['checkout_version'] != 2 ||
      (requestedId != null && id != requestedId) ||
      !RegExp(r'^ONG-E3-[0-9]{17}-[A-F0-9]{8}$').hasMatch(invoice) ||
      kind == null ||
      orderStatusGroup(kind).name != row['status_group'] ||
      !const {
        'pending',
        'paid',
        'failed',
        'expired',
        'refunded',
      }.contains(payment)) {
    throw AdminReadFailure.invalidResponse;
  }
  // The server can downgrade any ambiguous payment to review. The client
  // can never promote it from raw order/payment labels alone.
  final canonical = classifyOrderStatus(
    orderStatus: _text(row['status']),
    paymentStatus: payment,
    fulfillmentReview: flagged,
    canResumePayment: kind == OrderStatusKind.attemptFailed,
    stockReturnConfirmed:
        kind == OrderStatusKind.cancelled &&
        payment == 'paid' &&
        FulfillmentRepository.featureEnabled,
    cancellationConfirmed:
        kind == OrderStatusKind.expired || kind == OrderStatusKind.cancelled,
  );
  if (kind != OrderStatusKind.review && kind != canonical) {
    throw AdminReadFailure.invalidResponse;
  }
  AdminOrderAmounts? details;
  if (requestedId != null) {
    final expiry = _field(row, 'payment_expires_at');
    final subtotal = _count(row['subtotal']);
    final shipping = _count(row['shipping_cost']);
    if (subtotal + shipping != total && kind != OrderStatusKind.review) {
      throw AdminReadFailure.invalidResponse;
    }
    details = (
      subtotal: subtotal,
      shipping: shipping,
      etd: _nullableString(_field(row, 'courier_etd')),
      expiresAt: expiry == null ? null : _utc(expiry),
    );
  }
  return (
    id: id,
    invoice: invoice,
    kind: kind,
    payment: payment,
    flagged: flagged,
    total: total,
    createdAt: _utc(row['created_at']),
    courier: _nullableString(_field(row, 'courier_name')),
    service: _nullableString(_field(row, 'courier_service')),
    details: details,
  );
}

int? _metric(Object? value) {
  final data = _map(value);
  return switch ((data['status'], data['value'])) {
    ('ready', final int count) when count >= 0 => count,
    ('unavailable', null) when data.containsKey('value') => null,
    _ => throw AdminReadFailure.invalidResponse,
  };
}

Map<String, dynamic> _map(Object? value) => value is Map<String, dynamic>
    ? value
    : throw AdminReadFailure.invalidResponse;

Object? _field(Map<String, dynamic> data, String name) => data.containsKey(name)
    ? data[name]
    : throw AdminReadFailure.invalidResponse;

Iterable<Map<String, dynamic>> _items(Object? value) => value is List<dynamic>
    ? value.map(_map)
    : throw AdminReadFailure.invalidResponse;

Iterable<String> _strings(Object? value) => value is List<dynamic>
    ? value.map(_text)
    : throw AdminReadFailure.invalidResponse;

String _id(Object? value) => value is String && _uuid.hasMatch(value)
    ? value.toLowerCase()
    : throw AdminReadFailure.invalidResponse;

String _string(Object? value) =>
    value is String ? value : throw AdminReadFailure.invalidResponse;

String _text(Object? value) => value is String && value.trim().isNotEmpty
    ? value
    : throw AdminReadFailure.invalidResponse;

String? _nullableString(Object? value) => value == null ? null : _string(value);

int _int(Object? value) =>
    value is int ? value : throw AdminReadFailure.invalidResponse;

int _count(Object? value) =>
    value is int && value >= 0 ? value : throw AdminReadFailure.invalidResponse;

int? _nullableCount(Object? value) => value == null ? null : _count(value);

bool _bool(Object? value) =>
    value is bool ? value : throw AdminReadFailure.invalidResponse;
