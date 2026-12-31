import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/order_detail.dart';
import '../models/supabase_session.dart';

enum FulfillmentFailure implements Exception {
  session('Sesi berakhir. Silakan masuk kembali.'),
  denied('Akun ini tidak memiliki izin pengiriman.'),
  outsideScope('Pengiriman tidak tersedia untuk pesanan ini.'),
  conflict('Pesanan perlu diperiksa. Muat ulang detail sebelum melanjutkan.'),
  unavailable(
    'Status pengiriman belum dapat dipastikan. Periksa kembali sebelum mencoba lagi.',
  );

  const FulfillmentFailure(this.message);
  final String message;
}

typedef Fulfillment = ({
  OrderStatusKind kind,
  DateTime createdAt,
  DateTime paidAt,
  String? awb,
  DateTime? awbAddedAt,
  DateTime? shippedAt,
  DateTime? receivedAt,
});

enum OrderEvent { processing, shipped, waybill, completed }

typedef OrderNotice = ({
  String orderId,
  String invoice,
  OrderEvent kind,
  DateTime at,
  bool unread,
});

typedef OrderInbox = ({List<OrderNotice> items, int unreadCount, bool hasMore});

/// The audience selects the operation only. Auth, ownership, payment evidence
/// and valid transitions are enforced together on the local server.
class FulfillmentRepository {
  FulfillmentRepository({
    required http.Client client,
    required SupabaseSession? Function() readSession,
    required String origin,
    required this.operator,
    bool enabled = featureEnabled,
  }) : _client = client,
       _readSession = readSession,
       _owner = readSession()?.userId,
       _enabled = enabled && origin == localOrigin;

  static const localOrigin = 'http://127.0.0.1:56821';
  static const featureEnabled = bool.fromEnvironment(
    'ONGKIRIN_FULFILLMENT_LOCAL',
  );
  final http.Client _client;
  final SupabaseSession? Function() _readSession;
  final bool _enabled;
  final String? _owner;
  final bool operator;

  static bool eligible(OrderStatusKind kind) =>
      kind == OrderStatusKind.paid ||
      kind == OrderStatusKind.shipped ||
      kind == OrderStatusKind.completed;

  static bool validAwb(String value) =>
      RegExp(r'^[A-Z0-9][A-Z0-9-]{2,38}[A-Z0-9]$').hasMatch(value);

  Future<Fulfillment> read(String orderId) =>
      _order(orderId, operator ? 'ADM-FULFILLMENT' : 'SHOP-FULFILLMENT');

  Future<Fulfillment> confirm(String orderId, {String? awb}) =>
      _order(orderId, operator ? 'ADM-SHIP' : 'SHOP-RECEIVE', awb: awb);

  Future<Fulfillment> addWaybill(String orderId, String awb) =>
      _order(orderId, 'ADM-RESI', awb: awb);

  Future<T> _call<T>(
    String operation,
    Map<String, Object> fields,
    T Function(Map<String, dynamic>) decode,
  ) async {
    if (!_enabled) throw FulfillmentFailure.denied;
    final session = _readSession();
    if (session == null ||
        session.isExpired ||
        session.accessToken.isEmpty ||
        _owner == null ||
        _owner.isEmpty ||
        session.userId != _owner) {
      throw FulfillmentFailure.session;
    }
    try {
      final request =
          http.Request(
              'POST',
              Uri.parse('$localOrigin/functions/v1/order-fulfillment-v1'),
            )
            ..followRedirects = false
            ..headers.addAll({
              'content-type': 'application/json',
              'authorization': 'Bearer ${session.accessToken}',
            })
            ..body = jsonEncode({'operation': operation, ...fields});
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 12));
      final current = _readSession();
      if (current?.userId != _owner ||
          current?.accessToken != session.accessToken) {
        throw FulfillmentFailure.session;
      }
      if (response.statusCode != 200) {
        throw switch (response.statusCode) {
          401 => FulfillmentFailure.session,
          403 => FulfillmentFailure.denied,
          404 => FulfillmentFailure.outsideScope,
          409 => FulfillmentFailure.conflict,
          _ => FulfillmentFailure.unavailable,
        };
      }
      final body =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>;
      if (body['schema_version'] != 1 ||
          body['operation'] != operation ||
          body['scope_label'] != (operator ? 'isolated_demo' : 'own') ||
          body['data_status'] != 'ready' ||
          DateTime.tryParse(body['as_of'] as String) == null) {
        throw FulfillmentFailure.unavailable;
      }
      return decode(data);
    } on FulfillmentFailure {
      rethrow;
    } catch (_) {
      throw FulfillmentFailure.unavailable;
    }
  }

  Future<Fulfillment> _order(String id, String operation, {String? awb}) async {
    if (awb != null && (!operator || !validAwb(awb))) {
      throw FulfillmentFailure.denied;
    }
    return _call(operation, {'order_id': id, 'awb': ?awb}, (
      data,
    ) {
      if (data['order_id'] != id) throw FulfillmentFailure.unavailable;
      final kind = switch (data['status']) {
        'processing' => OrderStatusKind.paid,
        'shipped' => OrderStatusKind.shipped,
        'completed' => OrderStatusKind.completed,
        _ => throw FulfillmentFailure.unavailable,
      };
      DateTime? time(String key) =>
          data[key] == null ? null : DateTime.parse(data[key] as String);
      final sent = time('shipped_at');
      final received = time('received_at');
      final added = time('awb_added_at');
      final created = time('created_at')!;
      final paid = time('paid_at')!;
      final number = data['awb'] as String?;
      if (created.isAfter(paid) ||
          sent != null && sent.isBefore(paid) ||
          awb != null && number != awb ||
          number != null && (sent == null || !validAwb(number)) ||
          added != null &&
              (number == null ||
                  added.isBefore(sent!) ||
                  received != null && added.isAfter(received)) ||
          (kind == OrderStatusKind.paid) != (sent == null) ||
          (kind == OrderStatusKind.completed) != (received != null) ||
          received != null && received.isBefore(sent!) ||
          operation == 'ADM-SHIP' && sent == null ||
          operation == 'SHOP-RECEIVE' && received == null) {
        throw FulfillmentFailure.unavailable;
      }
      return (
        kind: kind,
        createdAt: created,
        paidAt: paid,
        awb: number,
        awbAddedAt: added,
        shippedAt: sent,
        receivedAt: received,
      );
    });
  }

  Future<OrderInbox> inbox({bool unread = false, OrderNotice? after}) => _call(
    operator ? 'ADM-INBOX' : 'SHOP-INBOX',
    {
      'unread': unread,
      if (after != null) ...{
        'order_id': after.orderId,
        'kind': after.kind.name,
      },
    },
    (data) {
      final items = (data['items'] as List)
          .map((row) {
            final notice = (
              orderId: row['order_id'] as String,
              invoice: row['invoice_number'] as String,
              kind: OrderEvent.values.byName(row['kind'] as String),
              at: DateTime.parse(row['at_time'] as String),
              unread: row['unread'] as bool,
            );
            if (notice.orderId.isEmpty ||
                notice.invoice.isEmpty ||
                (unread && !notice.unread)) {
              throw FulfillmentFailure.unavailable;
            }
            return notice;
          })
          .toList(growable: false);
      final more = data['has_more'] as bool;
      final count = data['unread_count'] as int;
      if (items.length > 20 ||
          more && items.length != 20 ||
          count < items.where((e) => e.unread).length) {
        throw FulfillmentFailure.unavailable;
      }
      return (items: items, hasMore: more, unreadCount: count);
    },
  );

  Future<void> markRead(OrderNotice notice) => _call(
    operator ? 'ADM-READ' : 'SHOP-READ',
    {'order_id': notice.orderId, 'kind': notice.kind.name},
    (data) {
      if (data['marked'] != true) throw FulfillmentFailure.unavailable;
    },
  );
}
