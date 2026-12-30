// Called by the disposable A4 runner. Session material only crosses stdin.
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:ongkirin/data/models/order_detail.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/repositories/admin_read_repository.dart';

void check(bool valid) {
  if (!valid) throw StateError('Unexpected local order result');
}

Future<void> main() async {
  final client = http.Client();
  var step = 'configuration';
  try {
    final config =
        jsonDecode(await stdin.transform(utf8.decoder).join()) as Map;
    final session = SupabaseSession.fromStored(
      accessToken: config['token'] as String,
    );
    final repository = AdminReadRepository(
      client: client,
      origin: Uri.parse(config['url'] as String),
      publishableKey: config['apikey'] as String,
      readSession: () => session,
      enabled: true,
    );
    step = 'capabilities';
    final allowed = (await repository.fetchCapabilities()).data;
    check(allowed.containsAll({'ADM-METRICS-O', 'ADM-ORDER-L', 'ADM-ORDER-D'}));
    step = 'metrics';
    final metrics = (await repository.fetchOrderMetrics()).data;
    check(metrics.pending == 1 && metrics.flagged == 0);
    step = 'pagination';
    String? cursor;
    final seen = <String>{};
    final kinds = <OrderStatusKind>{};
    do {
      final page = (await repository.fetchOrders(
        limit: 1,
        cursor: cursor,
      )).data;
      final row = page.items.single;
      check(seen.add(row.id));
      kinds.add(row.kind);
      cursor = page.nextCursor;
    } while (cursor != null);
    check(
      seen.length == 3 &&
          kinds.containsAll({
            OrderStatusKind.attemptFailed,
            OrderStatusKind.paid,
            OrderStatusKind.expired,
          }),
    );
    step = 'filter';
    final paid = (await repository.fetchOrders(
      group: OrderStatusGroup.processing,
    )).data.items.single;
    step = 'details';
    final order = (await repository.fetchOrderDetail(paid.id)).data;
    check(
      order.invoice == paid.invoice &&
          order.kind == OrderStatusKind.paid &&
          order.details!.subtotal == 4500 &&
          order.details!.shipping == 5000 &&
          order.total == 9500,
    );
    stdout.write('PASS');
  } catch (error) {
    final kind = error is AdminReadFailure ? error.name : 'unexpected result';
    stderr.write('A4 failed at $step ($kind)');
    exitCode = 1;
  } finally {
    client.close();
  }
}
