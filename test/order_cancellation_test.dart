import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ongkirin/core/invoice/invoice_document.dart';
import 'package:ongkirin/data/models/order_detail.dart';
import 'package:ongkirin/data/models/order_summary.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/repositories/fulfillment_repository.dart';
import 'package:ongkirin/features/orders/fulfillment_panel.dart';

const id = '00000000-0000-4000-8000-000000000004';
const account = SupabaseSession(userId: 'owner', accessToken: 'fixture');
const created = '2026-12-31T00:00:00Z';
const paid = '2026-12-31T00:01:00Z';
const requested = '2026-12-31T00:02:00Z';
const decided = '2026-12-31T00:03:00Z';

Map<String, dynamic> data(String stage) {
  final pending = ['available', 'protected'].contains(stage);
  final done = ['released', 'restocked'].contains(stage);
  return {
    'order_id': id,
    'status': pending
        ? 'pending'
        : done
        ? 'cancelled'
        : 'processing',
    'created_at': created,
    'paid_at': pending || stage == 'released' ? null : paid,
    'cancellation': stage == 'processing' ? null : stage,
    'requested_at': ['requested', 'restocked', 'declined'].contains(stage)
        ? requested
        : null,
    'decided_at': done || stage == 'declined' ? decided : null,
  };
}

FulfillmentRepository repo(
  bool admin,
  Map<String, dynamic> Function(String op) execute,
) => FulfillmentRepository(
  client: MockClient((request) async {
    final body = jsonDecode(request.body);
    final op = body['operation'] as String;
    expect(body, {'operation': op, 'order_id': id});
    return http.Response(
      jsonEncode({
        'operation': op,
        'scope_label': admin ? 'isolated_demo' : 'own',
        'schema_version': 1,
        'as_of': decided,
        'data_status': 'ready',
        'data': execute(op),
      }),
      200,
    );
  }),
  readSession: () => account,
  origin: FulfillmentRepository.localOrigin,
  operator: admin,
  enabled: true,
);

Future<void> show(
  WidgetTester tester,
  bool admin,
  String stage,
  List<String> calls, {
  VoidCallback? onChanged,
}) async {
  tester.view.physicalSize = const Size(320, 760);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final service = repo(admin, (op) {
    calls.add(op);
    return data(switch (op) {
      'SHOP-REQUEST' => 'requested',
      'ADM-APPROVE' => 'restocked',
      'ADM-DECLINE' => 'declined',
      'SHOP-CANCEL' || 'ADM-CANCEL' => 'released',
      _ => stage,
    });
  });
  await tester.pumpWidget(
    MaterialApp(
      builder: (_, child) => MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 760),
          textScaler: TextScaler.linear(2),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: FulfillmentPanel(
            repository: service,
            orderId: id,
            invoice: 'ONG-E3-20261231000000000-ABCD12AB',
            kind: ['protected', 'available'].contains(stage)
                ? OrderStatusKind.pending
                : OrderStatusKind.paid,
            onChanged: onChanged ?? () {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> click(WidgetTester tester, String label) async {
  final button = find.text(label);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  test('cancelled sales require evidence and never imply a refund', () {
    final row = <String, dynamic>{
      'id': id,
      'status': 'cancelled',
      'payment_status': 'paid',
      'checkout_version': 2,
      'created_at': created,
      'local_cancelled_at': decided,
      'total': 10,
      'subtotal': 10,
      'shipping_cost': 0,
    };
    expect(OrderSummary.fromJson(row).statusKind, OrderStatusKind.cancelled);
    expect(OrderDetail.fromJson(row).statusKind, OrderStatusKind.cancelled);
    expect(
      InvoiceDocument.html(OrderDetail.fromJson(row)),
      contains('Pengembalian dana belum terkonfirmasi'),
    );
    for (final override in [
      {'checkout_version': 1},
      {'local_cancelled_at': null},
      {'fulfillment_review': true},
      {'status': 'processing'},
    ]) {
      expect(
        OrderDetail.fromJson({...row, ...override}).statusKind,
        OrderStatusKind.review,
      );
    }
    final unpaid = {...row, 'payment_status': 'pending'};
    expect(OrderSummary.fromJson(unpaid).statusKind, OrderStatusKind.cancelled);
    expect(
      InvoiceDocument.html(OrderDetail.fromJson(unpaid)),
      contains('Belum dibayar'),
    );
  });

  test(
    'client rejects the wrong decision, wrong actor and inverted timeline',
    () async {
      final buyer = repo(false, (_) => fail('wrong role sent'));
      await expectLater(
        buyer.cancel(id, CancellationAction.approve),
        throwsA(FulfillmentFailure.denied),
      );
      for (final row in [
        data('requested'),
        data('released'),
        {...data('restocked'), 'decided_at': created},
        {...data('restocked'), 'shipped_at': paid},
        {...data('restocked'), 'paid_at': null},
      ]) {
        await expectLater(
          repo(true, (_) => row).cancel(id, CancellationAction.approve),
          throwsA(FulfillmentFailure.unavailable),
        );
      }
    },
  );
  for (final admin in [true, false]) {
    testWidgets('no early release with active payment (admin=$admin)', (
      tester,
    ) async {
      final calls = <String>[];
      await show(tester, admin, 'protected', calls);
      expect(find.text('Batalkan pesanan'), findsNothing);
      expect(find.text('Tandai dikirim'), findsNothing);
      expect(find.text('Menunggu kepastian pembayaran'), findsOneWidget);
      expect(calls, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  }
  for (final (admin, stage, action, confirm, op, finalLabel) in [
    (
      false,
      'available',
      'Batalkan pesanan',
      'Ya, batalkan',
      'SHOP-CANCEL',
      'Pesanan dibatalkan',
    ),
    (
      true,
      'available',
      'Batalkan pesanan',
      'Ya, batalkan',
      'ADM-CANCEL',
      'Pesanan dibatalkan',
    ),
    (
      false,
      'processing',
      'Ajukan pembatalan',
      'Ya, ajukan',
      'SHOP-REQUEST',
      'Pembatalan diajukan',
    ),
    (
      true,
      'requested',
      'Setujui pembatalan',
      'Ya, setujui',
      'ADM-APPROVE',
      'Pesanan dibatalkan',
    ),
    (
      true,
      'requested',
      'Tolak pembatalan',
      'Ya, tolak',
      'ADM-DECLINE',
      'Tandai dikirim',
    ),
  ]) {
    testWidgets('confirm $op at 320px 200% and refresh once', (tester) async {
      final calls = <String>[];
      int updates = 0;
      await show(tester, admin, stage, calls, onChanged: () => updates++);
      expect(find.text('Tandai dikirim'), findsNothing);
      await click(tester, action);
      await click(tester, 'Kembali');
      expect(calls, hasLength(1));
      await click(tester, action);
      await click(tester, confirm);
      expect(calls, [admin ? 'ADM-FULFILLMENT' : 'SHOP-FULFILLMENT', op]);
      expect(find.text(finalLabel), findsWidgets);
      expect(find.text(action), findsNothing);
      expect(updates, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
