import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ongkirin/data/models/order_detail.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/repositories/fulfillment_repository.dart';
import 'package:ongkirin/features/orders/fulfillment_panel.dart';

const id = '00000000-0000-4000-8000-000000000024';
const account = SupabaseSession(userId: 'owner', accessToken: 'fixture');
const origin = FulfillmentRepository.localOrigin;

http.Response response(
  String operation,
  String status, {
  String order = id,
  String? scope,
}) => http.Response(
  jsonEncode({
    'schema_version': 1,
    'operation': operation,
    'scope_label':
        scope ?? (operation.startsWith('ADM-') ? 'isolated_demo' : 'own'),
    'data_status': 'ready',
    'as_of': '2026-12-31T08:00:00Z',
    'data': {
      'order_id': order,
      'created_at': '2026-12-31T05:00:00Z',
      'paid_at': '2026-12-31T06:00:00Z',
      'status': status,
      'shipped_at': status == 'processing' ? null : '2026-12-31T07:00:00Z',
      'received_at': status == 'completed' ? '2026-12-31T08:00:00Z' : null,
    },
  }),
  200,
);

void main() {
  test(
    'reject disabled, nonlocal, and switched users before sending',
    () async {
      int calls = 0;
      var current = account;
      FulfillmentRepository build(String host, bool enabled) =>
          FulfillmentRepository(
            client: MockClient((_) async {
              calls++;
              return http.Response('', 500);
            }),
            readSession: () => current,
            origin: host,
            operator: false,
            enabled: enabled,
          );
      final pinned = build(origin, true);
      for (final repository in [
        build(origin, false),
        build('https://example.invalid', true),
      ]) {
        await expectLater(
          repository.confirm(id),
          throwsA(FulfillmentFailure.denied),
        );
      }
      current = const SupabaseSession(userId: 'other', accessToken: 'other');
      await expectLater(
        pinned.confirm(id),
        throwsA(FulfillmentFailure.session),
      );
      expect(calls, 0);
    },
  );

  test(
    'wrong order, scope, stale state or conflict cannot report receipt',
    () async {
      for (final result in [
        response('SHOP-RECEIVE', 'completed', order: 'other'),
        response('SHOP-RECEIVE', 'completed', scope: 'isolated_demo'),
        response('SHOP-RECEIVE', 'shipped'),
        http.Response('private', 409),
      ]) {
        final repository = FulfillmentRepository(
          client: MockClient((_) async => result),
          readSession: () => account,
          origin: origin,
          operator: false,
          enabled: true,
        );
        await expectLater(
          repository.confirm(id),
          throwsA(
            result.statusCode == 409
                ? FulfillmentFailure.conflict
                : FulfillmentFailure.unavailable,
          ),
        );
      }
    },
  );

  for (final dispatch in [true, false]) {
    testWidgets(
      '${dispatch ? "Operator" : "Buyer"} confirms only once on narrow screens',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var changes = 0;
        final calls = <String>[];
        final write = Completer<http.Response>();
        final action = dispatch ? 'ADM-SHIP' : 'SHOP-RECEIVE';
        final client = MockClient((req) async {
          expect(
            req.url.toString(),
            '$origin/functions/v1/order-fulfillment-v1',
          );
          expect(req.followRedirects, isFalse);
          final input = jsonDecode(req.body);
          final op = input['operation'] as String;
          expect(input, {'operation': op, 'order_id': id});
          calls.add(op);
          if (op == action) return write.future;
          return response(op, dispatch ? 'processing' : 'shipped');
        });
        final repository = FulfillmentRepository(
          client: client,
          readSession: () => account,
          origin: origin,
          operator: dispatch,
          enabled: true,
        );
        await tester.pumpWidget(
          MaterialApp(
            builder: (_, child) => MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 740),
                textScaler: TextScaler.linear(2),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: FulfillmentPanel(
                  repository: repository,
                  orderId: id,
                  invoice: 'ONG-TEST-123',
                  kind: dispatch
                      ? OrderStatusKind.paid
                      : OrderStatusKind.shipped,
                  onChanged: () => changes++,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final cta = find.text(
          dispatch ? 'Tandai dikirim' : 'Konfirmasi penerimaan',
        );
        expect(calls, [dispatch ? 'ADM-FULFILLMENT' : 'SHOP-FULFILLMENT']);
        await tester.ensureVisible(cta);
        await tester.tap(cta);
        await tester.pumpAndSettle();
        expect(find.text('ONG-TEST-123'), findsOneWidget);
        await tester.tap(find.text('Kembali'));
        await tester.pumpAndSettle();
        expect(calls, hasLength(1));
        await tester.tap(cta);
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(dispatch ? 'Ya, sudah dikirim' : 'Ya, selesaikan pesanan'),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
        expect(changes, 0);
        expect(calls.last, action);
        expect(
          tester
              .widget<FilledButton>(
                find.ancestor(of: cta, matching: find.byType(FilledButton)),
              )
              .onPressed,
          isNull,
        );
        write.complete(response(action, dispatch ? 'shipped' : 'completed'));
        await tester.pumpAndSettle();
        expect(cta, findsNothing);
        expect(
          find.text(dispatch ? 'Paket dalam perjalanan' : 'Pesanan diterima'),
          findsOneWidget,
        );
        expect(changes, 1);
        expect(calls, hasLength(2));
        expect(tester.takeException(), isNull);
      },
    );
  }
}
