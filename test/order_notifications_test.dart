import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ongkirin/data/models/order_detail.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/repositories/fulfillment_repository.dart';
import 'package:ongkirin/features/info/notifications_screen.dart';
import 'package:ongkirin/features/orders/fulfillment_panel.dart';
import 'package:ongkirin/features/orders/order_notification_bell.dart';

const _id = '00000000-0000-4000-8000-000000000024';
const _invoice = 'ONG-E3-20261231000000000-ABCD1234';
const _sent = '2026-12-31T09:00:00Z';

FulfillmentRepository _repository(
  Map<String, Object?> Function(Map<String, dynamic>) process, {
  bool operator = false,
}) {
  final client = MockClient((req) async {
    final body = jsonDecode(req.body) as Map<String, dynamic>;
    return http.Response(
      jsonEncode({
        'operation': body['operation'],
        'data_status': 'ready',
        'as_of': _sent,
        'schema_version': 1,
        'scope_label': operator ? 'isolated_demo' : 'own',
        'data': process(body),
      }),
      200,
    );
  });
  addTearDown(client.close);
  return FulfillmentRepository(
    client: client,
    readSession: () =>
        const SupabaseSession(userId: 'owner', accessToken: 'fixture'),
    origin: FulfillmentRepository.localOrigin,
    enabled: true,
    operator: operator,
  );
}

Map<String, Object?> _page(bool unread) => {
  'unread_count': unread ? 1 : 0,
  'has_more': false,
  'items': [
    {
      'order_id': _id,
      'invoice_number': _invoice,
      'kind': 'shipped',
      'at_time': _sent,
      'unread': unread,
    },
  ],
};

Future<void> _narrow(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(320, 760);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      builder: (_, child) => MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 760),
          textScaler: TextScaler.linear(2),
        ),
        child: child!,
      ),
      home: child,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'inbox filters unread and marks only the selected notice before opening its order',
    (tester) async {
      final requests = <Map<String, dynamic>>[];
      var unread = true;
      String? opened;
      final repo = _repository((body) {
        requests.add(body);
        if (body['operation'] == 'SHOP-READ') {
          unread = false;
          return {'marked': true};
        }
        return _page(unread);
      });
      await _narrow(
        tester,
        Scaffold(
          body: Center(
            child: OrderNotificationBell(
              repository: repo,
              onOrder: (id) => opened = id,
            ),
          ),
        ),
      );
      expect(find.text('1'), findsOneWidget);
      await tester.tap(find.byTooltip('Notifikasi pesanan'));
      await tester.pumpAndSettle();
      expect(find.byType(NotificationsScreen), findsOneWidget);
      expect(requests.last, {'operation': 'SHOP-INBOX', 'unread': false});
      await tester.scrollUntilVisible(find.text('Semua'), 140);
      final filter = find.text('Belum dibaca').first;
      await tester.ensureVisible(filter);
      await tester.tap(filter);
      await tester.pumpAndSettle();
      expect(requests.last, {'operation': 'SHOP-INBOX', 'unread': true});
      final notice = find.text('Pesanan dikirim');
      await tester.scrollUntilVisible(notice, 120);
      await tester.tap(notice);
      await tester.pumpAndSettle();
      expect(opened, _id);
      expect(requests.where((r) => r['operation'] == 'SHOP-READ'), [
        {'operation': 'SHOP-READ', 'order_id': _id, 'kind': 'shipped'},
      ]);
      expect(find.text('1'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test('rejects invalid timestamps and mismatched waybill responses', () async {
    final repo = _repository(
      (body) => {
        'order_id': _id,
        'status': 'shipped',
        'awb': 'TEST-0003',
        'created_at': _sent,
        'paid_at': _sent,
        'shipped_at': _sent,
        'awb_added_at': '2026-12-29T20:00:00Z',
      },
      operator: true,
    );
    await expectLater(repo.read(_id), throwsA(FulfillmentFailure.unavailable));
    await expectLater(
      repo.addWaybill(_id, 'TEST-1033'),
      throwsA(FulfillmentFailure.unavailable),
    );
    await expectLater(
      repo.addWaybill(_id, 'bad input'),
      throwsA(FulfillmentFailure.denied),
    );
  });

  for (final later in [false, true]) {
    testWidgets(
      'operator validates waybill and displays server timeline, later=$later',
      (tester) async {
        final requests = <Map<String, dynamic>>[];
        final repo = _repository((body) {
          requests.add(body);
          final submitted = body['awb'] != null;
          return {
            'order_id': _id,
            'created_at': '2026-12-31T07:00:00Z',
            'paid_at': '2026-12-31T08:00:00Z',
            'status': submitted || later ? 'shipped' : 'processing',
            'shipped_at': submitted || later ? _sent : null,
            'awb': body['awb'],
            'awb_added_at': later && submitted ? '2026-12-31T10:00:00Z' : null,
            'received_at': null,
          };
        }, operator: true);
        await _narrow(
          tester,
          Scaffold(
            body: SingleChildScrollView(
              child: FulfillmentPanel(
                repository: repo,
                orderId: _id,
                invoice: _invoice,
                kind: later ? OrderStatusKind.shipped : OrderStatusKind.paid,
                onChanged: () {},
              ),
            ),
          ),
        );
        final cta = find.text(later ? 'Tambahkan resi' : 'Tandai dikirim');
        await tester.ensureVisible(cta);
        await tester.tap(cta);
        await tester.pumpAndSettle();
        final confirm = find.text(later ? 'Simpan resi' : 'Ya, sudah dikirim');
        await tester.enterText(find.byType(TextFormField), '---');
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(requests, hasLength(1));
        expect(find.textContaining('Gunakan 4'), findsOneWidget);
        await tester.enterText(find.byType(TextFormField), ' test-0042 ');
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(requests.last, {
          'operation': later ? 'ADM-RESI' : 'ADM-SHIP',
          'order_id': _id,
          'awb': 'TEST-0042',
        });
        expect(find.text('TEST-0042'), findsOneWidget);
        expect(find.text('Dikirim'), findsOneWidget);
        expect(
          find.text('Resi ditambahkan'),
          later ? findsOneWidget : findsNothing,
        );
        expect(find.text('Tambahkan resi'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test(
    'inbox uses an order and event cursor and keeps the audience separate',
    () async {
      final requests = <Map<String, dynamic>>[];
      final repo = _repository((body) {
        requests.add(body);
        return _page(true);
      }, operator: true);
      final first = await repo.inbox();
      await repo.inbox(after: first.items.last);
      expect(requests.last, {
        'operation': 'ADM-INBOX',
        'order_id': _id,
        'kind': 'shipped',
        'unread': false,
      });
    },
  );
}
