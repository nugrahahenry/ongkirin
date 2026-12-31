import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/config/supabase_config.dart';
import '../models/order_detail.dart';
import '../models/after_sales.dart';
import '../models/supabase_session.dart';

enum FulfillmentFailure implements Exception {
  session('Sesi berakhir. Silakan masuk kembali.'),
  invalid('Periksa alasan, keterangan, dan foto bukti.'),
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
  OrderSupport? support,
  DateTime createdAt,
  DateTime? paidAt,
  CancellationState? cancellation,
  DateTime? requestedAt,
  DateTime? decidedAt,
  String? awb,
  DateTime? awbAddedAt,
  DateTime? shippedAt,
  DateTime? receivedAt,
});

enum OrderEvent {
  processing,
  shipped,
  waybill,
  completed,
  requested,
  declined,
  cancelled,
  support,
}

enum CancellationState {
  available,
  protected,
  requested,
  declined,
  restocked,
  released,
}

enum CancellationAction { release, request, approve, decline }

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
    bool? enabled,
  }) : _client = client,
       _readSession = readSession,
       _owner = readSession()?.userId,
       _origin = origin,
       _enabled = (enabled ?? featureEnabled) && supportsOrigin(origin);

  static const localOrigin = 'http://127.0.0.1:56821';
  static bool get featureEnabled => SupabaseConfig.hostedBuild
      ? SupabaseConfig.hostedFulfillment
      : const bool.fromEnvironment('ONGKIRIN_FULFILLMENT_LOCAL');
  static bool supportsOrigin(String origin) => SupabaseConfig.hostedBuild
      ? SupabaseConfig.hostedFulfillment && origin == SupabaseConfig.projectUrl
      : origin == localOrigin;
  final String _origin;
  final http.Client _client;
  final SupabaseSession? Function() _readSession;
  final bool _enabled;
  final String? _owner;
  final bool operator;

  static bool eligible(OrderStatusKind kind) =>
      kind == OrderStatusKind.pending ||
      kind == OrderStatusKind.cancelled ||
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

  Future<Fulfillment> cancel(
    String orderId,
    CancellationAction action, {
    ClaimEvidence? proof,
  }) async {
    final op = switch (action) {
      CancellationAction.release => operator ? 'ADM-CANCEL' : 'SHOP-CANCEL',
      CancellationAction.request when !operator => 'SHOP-REQUEST',
      CancellationAction.approve when operator => 'ADM-APPROVE',
      CancellationAction.decline when operator => 'ADM-DECLINE',
      _ => throw FulfillmentFailure.denied,
    };
    if ((action == CancellationAction.request) != (proof != null)) {
      throw FulfillmentFailure.invalid;
    }
    return _order(orderId, op, proof: proof);
  }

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
              Uri.parse('$_origin/functions/v1/order-fulfillment-v1'),
            )
            ..followRedirects = false
            ..headers.addAll({
              if (SupabaseConfig.hostedFulfillment) 'apikey': SupabaseConfig.publishableKey,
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
          422 => FulfillmentFailure.invalid,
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

  Future<Fulfillment> _order(
    String id,
    String operation, {
    String? awb,
    ClaimEvidence? proof,
  }) async {
    if (awb != null && (!operator || !validAwb(awb))) {
      throw FulfillmentFailure.denied;
    }
    return _call(
      operation,
      {'order_id': id, 'awb': ?awb, ...?proof?.encode()},
      (data) {
        if (data['order_id'] != id) throw FulfillmentFailure.unavailable;
        final kind = switch (data['status']) {
          'pending' => OrderStatusKind.pending,
          'cancelled' => OrderStatusKind.cancelled,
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
        final paid = time('paid_at');
        final requested = time('requested_at');
        final decided = time('decided_at');
        final state = data['cancellation'] == null
            ? null
            : CancellationState.values.byName(data['cancellation'] as String);
        final expected = switch (operation) {
          'ADM-CANCEL' || 'SHOP-CANCEL' => CancellationState.released,
          'ADM-APPROVE' => CancellationState.restocked,
          'ADM-DECLINE' => CancellationState.declined,
          'SHOP-REQUEST' => CancellationState.requested,
          _ => null,
        };
        final valid = switch (state) {
          CancellationState.available || CancellationState.protected =>
            kind == OrderStatusKind.pending &&
                paid == null &&
                requested == null &&
                decided == null,
          CancellationState.released =>
            kind == OrderStatusKind.cancelled &&
                paid == null &&
                requested == null &&
                decided != null,
          CancellationState.restocked =>
            kind == OrderStatusKind.cancelled &&
                paid != null &&
                requested != null &&
                decided != null,
          CancellationState.requested =>
            kind == OrderStatusKind.paid &&
                paid != null &&
                requested != null &&
                decided == null,
          CancellationState.declined || null =>
            (kind == OrderStatusKind.paid ||
                    kind == OrderStatusKind.shipped ||
                    kind == OrderStatusKind.completed) &&
                paid != null &&
                (state == null
                    ? requested == null && decided == null
                    : requested != null && decided != null),
        };
        final timeline = [
          created,
          ?paid,
          ?requested,
          ?decided,
          ?sent,
          ?added,
          ?received,
        ];
        for (var i = 1; i < timeline.length; i++) {
          if (timeline[i].isBefore(timeline[i - 1])) {
            throw FulfillmentFailure.unavailable;
          }
        }
        final number = data['awb'] as String?;
        if (!valid ||
            expected != null && expected != state ||
            awb != null && number != awb ||
            number != null && (sent == null || !validAwb(number)) ||
            added != null && number == null ||
            (kind == OrderStatusKind.shipped ||
                    kind == OrderStatusKind.completed) !=
                (sent != null) ||
            (kind == OrderStatusKind.completed) != (received != null) ||
            operation == 'ADM-SHIP' && sent == null ||
            operation == 'SHOP-RECEIVE' && received == null) {
          throw FulfillmentFailure.unavailable;
        }
        return (
          kind: kind,
          support: data['support'] == null
              ? null
              : OrderSupport.decode(data['support'] as Map<String, dynamic>),
          createdAt: created,
          paidAt: paid,
          cancellation: state,
          requestedAt: requested,
          decidedAt: decided,
          awb: number,
          awbAddedAt: added,
          shippedAt: sent,
          receivedAt: received,
        );
      },
    );
  }

  Future<ClaimEvidence> proof(String id) =>
      _call(operator ? 'ADM-PROOF' : 'SHOP-PROOF', {'order_id': id}, (data) {
        if (data['order_id'] != id) throw FulfillmentFailure.unavailable;
        return ClaimEvidence(
          data['reason'] as String,
          data['description'] as String,
          base64Decode(data['photo'] as String),
        );
      });

  Future<OrderSupport> submitIssue(String id, ClaimEvidence proof) => _call(
    'SHOP-ISSUE',
    {'order_id': id, ...proof.encode()},
    (data) => _support(data, id, proof.reason, 0),
  );

  Future<OrderSupport> decide(String id, String action, int revision) => _call(
    operator ? 'ADM-SUPPORT' : 'SHOP-SUPPORT',
    {'order_id': id, 'action': action, 'revision': revision},
    (data) => _support(data, id, action, revision),
  );

  OrderSupport _support(
    Map<String, dynamic> data,
    String id,
    String action,
    int revision,
  ) {
    final value = OrderSupport.decode(data['support'] as Map<String, dynamic>);
    if (data['order_id'] != id ||
        value.history.length != revision + 1 ||
        value.latest != action ||
        (action == 'approve_refund' && value.creditedAt == null)) {
      throw FulfillmentFailure.unavailable;
    }
    return value;
  }

  Future<CasePage> cases(String bucket, {String? after}) => _call(
    'ADM-CASES',
    {'action': bucket, 'order_id': ?after},
    (data) => (
      more: data['has_more'] as bool,
      items: [
        for (final row in data['items'] as List)
          (
            orderId: row['order_id'] as String,
            invoice: row['invoice_number'] as String,
            event: (
              action: row['action'] as String,
              at: DateTime.parse(row['at'] as String),
            ),
          ),
      ],
    ),
  );

  Future<StoreBalance> balance() => _call('SHOP-BALANCE', {}, (data) {
    final balance = data['balance'] as int;
    if (balance < 0) throw FulfillmentFailure.unavailable;
    return (
      balance: balance,
      entries: [
        for (final row in data['entries'] as List)
          (
            invoice: row['invoice_number'] as String,
            amount: row['amount'] as int,
            at: DateTime.parse(row['at'] as String),
            credit: row['kind'] == 'refund',
          ),
      ],
    );
  });

  Future<void> payBalance(String id, int total) =>
      _call('SHOP-PAY-BALANCE', {'order_id': id, 'total': total}, (data) {
        if (total <= 0 ||
            data['order_id'] != id ||
            data['total'] != total ||
            data['status'] != 'processing') {
          throw FulfillmentFailure.unavailable;
        }
      });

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
