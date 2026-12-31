// Browser-only. Run via node tool/refund-e2e.mjs.
// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:ongkirin/data/models/after_sales.dart';
import 'package:ongkirin/data/models/order_detail.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/repositories/fulfillment_repository.dart';
import 'package:ongkirin/features/orders/after_sales_panel.dart';
import 'package:ongkirin/features/orders/claim_photo_web.dart';
import 'package:ongkirin/features/orders/fulfillment_panel.dart';
import 'package:ongkirin/features/payment/store_balance.dart';

const _port = int.fromEnvironment('REFUND_PORT');
Uri _route(String path) => Uri.http('127.0.0.1:$_port', path);

// The test harness supplies real, disposable Auth sessions outside the browser.
// Forward the app's request body and the unmodified Edge response.
class _Bridge extends http.BaseClient {
  _Bridge(this.role);
  final String role;
  final _client = http.Client();
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.toString() !=
            '${FulfillmentRepository.localOrigin}/functions/v1/order-fulfillment-v1' ||
        request.method != 'POST') {
      throw StateError('Unexpected destination');
    }
    final forwarded = http.Request('POST', _route(role))
      ..headers['content-type'] = 'application/json'
      ..bodyBytes = await request.finalize().toBytes();
    return _client.send(forwarded);
  }

  @override
  void close() => _client.close();
}

Future<Map<String, dynamic>> _checkout(String stage) async {
  final response = await http.post(
    _route(stage),
    headers: {'content-type': 'application/json'},
    body: '{}',
  );
  if (response.statusCode != 200) {
    throw StateError('Checkout $stage HTTP ${response.statusCode}');
  }
  return jsonDecode(response.body) as Map<String, dynamic>;
}

Future<Uint8List> _photo() async {
  // Synthetic photo fixture follows the picker’s File-to-JPEG path.
  final canvas = html.CanvasElement(width: 1440, height: 960);
  canvas.context2D
    ..fillStyle = '#f2f3f5'
    ..fillRect(0, 0, 1440, 960)
    ..fillStyle = '#c89759'
    ..fillRect(160, 150, 1100, 660)
    ..fillStyle = '#ffdb99'
    ..fillRect(620, 150, 160, 660)
    ..strokeStyle = '#362717'
    ..lineWidth = 20
    ..beginPath()
    ..moveTo(700, 150)
    ..lineTo(640, 300)
    ..lineTo(750, 370)
    ..lineTo(710, 465)
    ..stroke()
    ..fillStyle = '#14263d'
    ..font = 'bold 60px sans-serif'
    ..fillText('FIXTURE', 260, 715);
  final bytes = base64Decode(canvas.toDataUrl().split(',').last);
  return encodeClaimPhoto(
    html.File([bytes], 'fixture.png', {'type': 'image/png'}),
  );
}

void main() {
  testWidgets(
    'Chrome refund, admin review and a second wallet purchase',
    (tester) async {
      expect(_port, greaterThan(0));
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      FulfillmentRepository repo(String role) {
        final transport = _Bridge(role);
        addTearDown(transport.close);
        return FulfillmentRepository(
          client: transport,
          origin: FulfillmentRepository.localOrigin,
          readSession: () => SupabaseSession(userId: role, accessToken: role),
          operator: role == 'staff',
          enabled: true,
        );
      }

      final buyer = repo('buyer');
      final staff = repo('staff');
      Future<void> waitFor(Finder finder, String phase) async {
        for (var i = 0; i < 200; i++) {
          await tester.pump(const Duration(milliseconds: 30));
          if (finder.evaluate().isNotEmpty) {
            await tester.pump(const Duration(milliseconds: 400));
            return;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
        }
        throw StateError('Missing UI at $phase');
      }

      Future<void> click(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(finder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      Future<void> page(Widget child) async {
        await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: child));
        await tester.pump();
      }

      final first = (await tester.runAsync(() => _checkout('first')))!;
      final id = first['order_id'] as String;
      final invoice = first['invoice_number'] as String;
      Uint8List? uploaded;
      const description =
          'Kemasan robek pada bagian atas dan barang rusak saat paket dibuka oleh penerima';
      Widget detail(FulfillmentRepository reader) => Scaffold(
        body: SingleChildScrollView(
          child: FulfillmentPanel(
            repository: reader,
            orderId: id,
            invoice: invoice,
            kind: OrderStatusKind.shipped,
            onChanged: () {},
            pickPhoto: () async => uploaded = await _photo(),
          ),
        ),
      );
      await page(detail(buyer));
      await waitFor(find.text('Ajukan komplain'), 'buyer order');
      await click(find.text('Ajukan komplain'));
      await click(find.text(complaintReasons['damaged']!));
      await tester.enterText(find.byType(TextField), description);
      await tester.pump();
      await click(find.text('Pilih foto'));
      await waitFor(find.text('Ganti foto'), 'JPEG preview');
      expect(uploaded!.take(3), [255, 216, 255]);
      await click(find.text('Kirim komplain'));
      await waitFor(find.text('Komplain dalam tinjauan'), 'buyer submission');
      expect(find.text('Konfirmasi penerimaan'), findsNothing);
      debugPrint(
        'REFUND_STEP browser PNG converted and uploaded, complaint open',
      );

      // The admin shell uses the order ID popped by the selected queue row.
      await page(const Scaffold());
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      String? selected;
      nav
          .push<String>(
            MaterialPageRoute(builder: (_) => CaseQueueScreen(staff)),
          )
          .then((value) => selected = value);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await waitFor(find.textContaining(invoice), 'admin queue');
      await click(find.textContaining(invoice));
      expect(selected, id);
      await page(detail(staff));
      await waitFor(find.text('Setujui refund penuh'), 'admin review');
      await click(find.text('Setujui refund penuh'));
      await waitFor(find.text('Konfirmasi'), 'admin proof');
      expect(find.text(description), findsOneWidget);
      final image = tester.widget<Image>(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(Image),
        ),
      );
      expect(listEquals((image.image as MemoryImage).bytes, uploaded), isTrue);
      await click(find.text('Konfirmasi'));
      await waitFor(find.text('Saldo dikreditkan'), 'admin credit');
      await page(CaseQueueScreen(staff));
      await click(find.text('Riwayat refund'));
      await waitFor(find.textContaining(invoice), 'admin history');
      debugPrint(
        'REFUND_STEP matching proof and invoice, approval, refund history',
      );

      await page(BalanceScreen(buyer));
      await waitFor(find.text('Pengembalian dana'), 'credit');
      expect(find.text('Rp 9.500'), findsOneWidget);
      await click(find.text('Refund'));
      expect(find.text(invoice), findsOneWidget);
      final next = (await tester.runAsync(() => _checkout('next')))!;
      expect(next['order_id'], isNot(id));
      var paid = 0;
      await page(
        BalanceCheckout(
          repository: buyer,
          id: next['order_id'] as String,
          invoice: next['invoice_number'] as String,
          total: next['total'] as int,
          sandbox: const Text('Unexpected provider'),
          onOrder: () {},
          onPaid: () => paid++,
        ),
      );
      await waitFor(find.textContaining('dengan saldo'), 'payment choice');
      await click(find.textContaining('dengan saldo'));
      await waitFor(find.text('Pembayaran berhasil'), 'second payment');
      expect(paid, 1);
      expect(find.text('Unexpected provider'), findsNothing);
      final sale = (await tester.runAsync(
        () => staff.read(next['order_id'] as String),
      ))!;
      expect(sale.kind, OrderStatusKind.paid);
      await page(BalanceScreen(buyer));
      await waitFor(find.text('Rp 1.000'), 'remaining balance');
      expect(find.text('Pengembalian dana'), findsOneWidget);
      expect(find.text('Pembayaran pesanan'), findsNWidgets(2));
      debugPrint(
        'REFUND_STEP 9500 credited, 8500 spent, order processing, closing balance 1000',
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
