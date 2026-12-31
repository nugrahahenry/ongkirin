import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ongkirin/data/models/after_sales.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/repositories/fulfillment_repository.dart';
import 'package:ongkirin/features/orders/after_sales_panel.dart';
import 'package:ongkirin/features/payment/store_balance.dart';

const id = '00000000-0000-4000-8000-000000000001';
const invoice = 'ONG-E3-20261231000000000-ABCD12AB';
const at = '2026-12-31T12:00:00Z';
const item = {
  'invoice_number': invoice,
  'amount': 10000,
  'at': at,
  'kind': 'refund',
};

FulfillmentRepository endpoint(
  Map<String, dynamic> Function(String, Map<String, dynamic>) reply, {
  bool admin = false,
}) => FulfillmentRepository(
  client: MockClient((request) async {
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    final op = body['operation'] as String;
    final result = reply(op, body);
    return http.Response(
      jsonEncode({
        'operation': op,
        'scope_label': admin ? 'isolated_demo' : 'own',
        'schema_version': 1,
        'data_status': 'ready',
        'as_of': at,
        'data': result,
      }),
      200,
    );
  }),
  readSession: () =>
      const SupabaseSession(userId: 'fixture', accessToken: 'fixture'),
  origin: FulfillmentRepository.localOrigin,
  operator: admin,
  enabled: true,
);

Future<void> display(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(320, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

Future<void> click(WidgetTester tester, Finder button) async {
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  test('claim requires ten words and rejects contact details', () {
    expect(
      ClaimEvidence.words(
        'Tolong periksa isi pesanan karena saya hanya menerima satu barang',
      ),
      10,
    );
    expect(ClaimEvidence.words('... 111 x ! – dan'), 1);
    expect(ClaimEvidence.sensitive('https://example.invalid'), isTrue);
    expect(ClaimEvidence.sensitive('123456789'), isTrue);
  });

  testWidgets('buyer may request a new review without confirming receipt', (
    tester,
  ) async {
    int refreshed = 0;
    final actions = ['wrong_item', 'check_contents'];
    final repo = endpoint((op, body) {
      expect(op, 'SHOP-SUPPORT');
      expect(body['action'], 'reopen');
      expect(body['revision'], 2);
      return {
        'order_id': id,
        'support': {
          'total': 10000,
          'reason': 'wrong_item',
          'history': [
            for (final (index, action) in [...actions, 'reopen'].indexed)
              {'revision': index + 1, 'action': action, 'at': at},
          ],
        },
      };
    });
    final data = OrderSupport(10000, 'wrong_item', null, [
      for (final action in actions) (action: action, at: DateTime.parse(at)),
    ]);
    expect(data.blocksReceipt, isTrue);
    await display(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: AfterSalesPanel(
            repository: repo,
            support: data,
            id: id,
            invoice: invoice,
            received: false,
            refresh: () => refreshed++,
          ),
        ),
      ),
    );
    await click(tester, find.text('Masih bermasalah'));
    await click(tester, find.text('Konfirmasi'));
    expect(refreshed, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('refund history selects the exact order and omits other queues', (
    tester,
  ) async {
    final repo = endpoint((op, body) {
      expect(op, 'ADM-CASES');
      return {
        'items': [
          if (body['action'] == 'refunds')
            {
              'invoice_number': invoice,
              'order_id': id,
              'at': at,
              'action': 'approve_refund',
            },
        ],
        'has_more': false,
      };
    }, admin: true);
    await display(tester, CaseQueueScreen(repo));
    expect(find.textContaining(invoice), findsNothing);
    await click(tester, find.text('Riwayat refund'));
    expect(find.textContaining(invoice), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('balance history separates credits and purchases', (
    tester,
  ) async {
    final repo = endpoint(
      (_, _) => {
        'balance': 3000,
        'entries': [
          item,
          {...item, 'kind': 'purchase', 'amount': 7000},
        ],
      },
    );
    await display(tester, BalanceScreen(repo));
    expect(find.text('Pembayaran pesanan'), findsOneWidget);
    await click(tester, find.text('Refund'));
    expect(find.text('Pembayaran pesanan'), findsNothing);
    expect(find.text('Pengembalian dana'), findsOneWidget);
    expect(find.textContaining('Cairkan'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final mode in ['normal', 'protected', 'low', 'mismatch', 'empty']) {
    testWidgets(
      'balance checkout $mode is exclusive and bound to total and order',
      (tester) async {
        var paid = 0;
        final calls = <String>[];
        final repo = endpoint((op, body) {
          calls.add(op);
          if (op == 'SHOP-FULFILLMENT') {
            return {
              'order_id': id,
              'created_at': at,
              'status': 'pending',
              'cancellation': mode == 'protected' ? 'protected' : 'available',
            };
          }
          if (op == 'SHOP-BALANCE') {
            return {
              'balance': mode == 'empty'
                  ? 0
                  : mode == 'low'
                  ? 100
                  : 10000,
              'entries': [],
            };
          }
          expect(body, {
            'operation': 'SHOP-PAY-BALANCE',
            'order_id': id,
            'total': 10000,
          });
          return {
            'order_id': mode == 'mismatch' ? 'wrong' : id,
            'total': 10000,
            'status': 'processing',
          };
        });
        await display(
          tester,
          BalanceCheckout(
            repository: repo,
            id: id,
            invoice: invoice,
            total: 10000,
            sandbox: const Text('Snap mounted'),
            onPaid: () => paid++,
            onOrder: () {},
          ),
        );
        if (mode == 'protected' || mode == 'empty') {
          expect(find.text('Snap mounted'), findsOneWidget);
          expect(
            calls,
            mode == 'protected'
                ? ['SHOP-FULFILLMENT']
                : ['SHOP-FULFILLMENT', 'SHOP-BALANCE'],
          );
        } else if (mode == 'low') {
          expect(find.textContaining('dengan saldo'), findsNothing);
          await click(tester, find.text('Gunakan Midtrans Sandbox'));
          expect(find.text('Snap mounted'), findsOneWidget);
        } else {
          expect(find.text('Snap mounted'), findsNothing);
          await click(tester, find.textContaining('dengan saldo'));
          expect(find.text('Snap mounted'), findsNothing);
          expect(calls.where((e) => e == 'SHOP-PAY-BALANCE'), hasLength(1));
          expect(paid, mode == 'normal' ? 1 : 0);
          expect(
            find.text(
              mode == 'normal' ? 'Pembayaran berhasil' : 'Periksa pesanan',
            ),
            findsWidgets,
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
