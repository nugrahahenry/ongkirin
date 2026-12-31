import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/repositories/admin_read_repository.dart';
import 'package:ongkirin/features/admin/presentation/admin_local_workspace.dart';

const _invoice = 'ONG-E3-20261230000000123-ABCDEF12';
const _id = '00000000-0000-4000-8000-000000000081';
const _order = {
  'invoice_number': _invoice,
  'status': 'processing',
  'payment_status': 'paid',
  'id': _id,
  'fulfillment_review': false,
  'total': 9500,
  'subtotal': 4500,
  'shipping_cost': 5000,
  'created_at': '2026-12-30T00:00:00.123456Z',
  'courier_name': 'Demo',
  'courier_service': 'Test',
  'courier_etd': null,
  'payment_expires_at': null,
  'checkout_version': 2,
  'status_kind': 'paid',
  'status_group': 'processing',
  'recipient_name': 'Private fixture',
  'shipping_address': 'Private fixture',
};

class _Api {
  final calls = <Map<String, dynamic>>[];
  int detailStatus = 200;
  int listStatus = 200;
  String scope = 'isolated_demo';
  bool pages = false;

  Future<http.Response> request(http.Request request) async {
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    final op = body['operation'] as String;
    calls.add(body);
    if (!request.url.path.endsWith('/admin-orders-read-v1')) {
      return http.Response('', 404);
    }
    if (op == 'ADM-ORDER-D' && detailStatus != 200) {
      return http.Response('Private fixture', detailStatus);
    }
    if (op == 'ADM-ORDER-L' && listStatus != 200) {
      return http.Response('Private fixture', listStatus);
    }
    final paged =
        pages && body['cursor'] == null && body['status_group'] == null;
    final data = switch (op) {
      'ADM-METRICS-O' => {
        'pending_payment': {'status': 'unavailable', 'value': null},
        'fulfillment_review': {'status': 'ready', 'value': 7},
      },
      'ADM-ORDER-L' => {
        'items': [
          if (paged)
            for (var i = 0; i < 10; i++)
              {..._order, 'id': '00000000-0000-4000-8000-00000000009$i'}
          else if (body['status_group'] == null ||
              body['status_group'] == 'processing')
            _order,
        ],
        'next_cursor': paged ? 'cursor-page-two' : null,
      },
      'ADM-ORDER-D' => _order,
      _ => fail('Unexpected operation'),
    };
    return http.Response(
      jsonEncode({
        'schema_version': 1,
        'scope_label': scope,
        'operation': op,
        'as_of': '2026-12-30T00:00:00.123Z',
        'data_status': 'ready',
        'data': data,
      }),
      200,
    );
  }

  Future<void> mount(
    WidgetTester tester, {
    double width = 1440,
    bool detail = true,
    bool list = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = MockClient(request);
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: AdminLocalWorkspace(
          repository: AdminReadRepository(
            client: client,
            readSession: () => const SupabaseSession(
              accessToken: 'fixture',
              userId: '00000000-0000-4000-8000-000000000022',
            ),
            origin: Uri.parse('http://127.0.0.1:56721'),
            publishableKey: 'sb_publishable_fixture',
            enabled: true,
          ),
          onSignOut: () {},
          capabilities: {
            'ADM-CAP',
            'ADM-METRICS-O',
            if (list) 'ADM-ORDER-L',
            if (detail) 'ADM-ORDER-D',
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('7'), findsOneWidget);
    await tap(tester, find.text('Pesanan'));
  }
}

Future<void> tap(WidgetTester tester, Finder target) async {
  final finder = target.first;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  for (final width in [320.0, 1440.0]) {
    testWidgets('A4 filter and sanitized receipt on $width', (tester) async {
      final api = _Api();
      await api.mount(tester, width: width);
      expect(find.text(_invoice), findsOneWidget);
      expect(find.textContaining('Preview drawer'), findsNothing);
      await tap(tester, find.widgetWithText(ChoiceChip, 'Perlu Review'));
      expect(api.calls.last['status_group'], 'review');
      expect(find.text('Belum ada pesanan pada tab ini'), findsOneWidget);
      expect(
        find.text('Tidak ada pesanan yang cocok dengan filter.'),
        findsOneWidget,
      );
      await tap(tester, find.widgetWithText(ChoiceChip, 'Diproses'));
      await tap(tester, find.text('Lihat detail'));
      expect(api.calls.last, {'operation': 'ADM-ORDER-D', 'id': _id});
      expect(find.text('Ongkos kirim'), findsOneWidget);
      expect(find.text('Rp 5.000'), findsOneWidget);
      expect(find.textContaining('Private fixture'), findsNothing);
      expect(find.textContaining('Tandai lunas'), findsNothing);
      await tap(tester, find.byTooltip('Tutup panel (Esc)'));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('A4 metrics do not imply list visibility', (tester) async {
    final api = _Api();
    await api.mount(tester, list: false);
    expect(find.text('Akses daftar pesanan belum diberikan'), findsOneWidget);
    expect(api.calls.single['operation'], 'ADM-METRICS-O');
  });

  testWidgets('A4 list-only pagination and refresh discard stale page on 403', (
    tester,
  ) async {
    final api = _Api()..pages = true;
    await api.mount(tester, detail: false);
    expect(find.text('Lihat detail'), findsNothing);
    await tap(tester, find.text('Berikutnya'));
    expect(api.calls.last['cursor'], 'cursor-page-two');
    await tap(tester, find.text('Sebelumnya'));
    expect(api.calls.last.containsKey('cursor'), isFalse);
    api.listStatus = 403;
    await tap(tester, find.text('Muat ulang'));
    expect(find.text(_invoice), findsNothing);
    expect(find.text('Akses pesanan ditolak'), findsOneWidget);
    expect(find.textContaining('Private fixture'), findsNothing);
  });

  testWidgets(
    'A4 revoked detail does not reuse list data and scope mismatch fails closed',
    (tester) async {
      final api = _Api()..detailStatus = 401;
      await api.mount(tester);
      await tap(tester, find.text('Lihat detail'));
      expect(find.text('Sesi Admin berakhir'), findsOneWidget);
      expect(find.text('Ongkos kirim'), findsNothing);
      await tap(tester, find.byTooltip('Tutup panel (Esc)'));
      api.scope = 'demo';
      await tap(tester, find.text('Muat ulang'));
      expect(find.text(_invoice), findsNothing);
      expect(find.text('Pesanan belum dapat dimuat'), findsOneWidget);
    },
  );
}
