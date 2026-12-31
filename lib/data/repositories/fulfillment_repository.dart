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
  DateTime? shippedAt,
  DateTime? receivedAt,
});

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

  Future<Fulfillment> read(String orderId) =>
      _call(orderId, operator ? 'ADM-FULFILLMENT' : 'SHOP-FULFILLMENT');

  Future<Fulfillment> confirm(String orderId) =>
      _call(orderId, operator ? 'ADM-SHIP' : 'SHOP-RECEIVE');

  Future<Fulfillment> _call(String id, String operation) async {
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
            ..body = jsonEncode({'operation': operation, 'order_id': id});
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
          data['order_id'] != id ||
          DateTime.tryParse(body['as_of'] as String) == null) {
        throw FulfillmentFailure.unavailable;
      }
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
      if ((kind == OrderStatusKind.paid) != (sent == null) ||
          (kind == OrderStatusKind.completed) != (received != null) ||
          received != null && received.isBefore(sent!) ||
          operation == 'ADM-SHIP' && sent == null ||
          operation == 'SHOP-RECEIVE' && received == null) {
        throw FulfillmentFailure.unavailable;
      }
      return (kind: kind, shippedAt: sent, receivedAt: received);
    } on FulfillmentFailure {
      rethrow;
    } catch (_) {
      throw FulfillmentFailure.unavailable;
    }
  }
}
