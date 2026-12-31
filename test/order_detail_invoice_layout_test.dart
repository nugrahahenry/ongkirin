import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:ongkirin/data/models/order_detail.dart';
import 'package:ongkirin/data/models/order_summary.dart';
import 'package:ongkirin/data/repositories/orders_repository.dart';
import 'package:ongkirin/data/repositories/payment_repository.dart';
import 'package:ongkirin/data/services/supabase_rest_service.dart';
import 'package:ongkirin/features/commerce/commerce_controller.dart';
import 'package:ongkirin/features/orders/order_detail_screen.dart';
import 'package:ongkirin/features/orders/orders_controller.dart';
import 'package:ongkirin/features/payment/payment_controller.dart';

void main() {
  testWidgets(
    'paid order detail replaces checkout and keeps only the shell under it',
    (tester) async {
      final service = SupabaseRestService(
        client: MockClient((_) async => throw StateError('network')),
      );
      final orders = OrdersController(repository: _FixtureOrdersRepository());
      final commerce = CommerceController(service: service);
      final payment = PaymentController(
        repository: SupabasePaymentRepository(service: service),
        enabled: false,
      );
      addTearDown(service.close);
      addTearDown(orders.dispose);
      addTearDown(commerce.dispose);
      addTearDown(payment.dispose);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: navigator, home: const Text('Home')),
      );
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Text('Checkout')),
      );
      await tester.pumpAndSettle();
      OrderDetailScreen.openAfterPayment(
        navigator.currentState!,
        orderId: 'confirmed',
        orders: orders,
        payment: payment,
        commerce: commerce,
      );
      await tester.pumpAndSettle();
      expect(orders.detail?.id, 'confirmed');
      expect(find.text('Diproses'), findsOneWidget);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Checkout'), findsNothing);
    },
  );
  for (final scenario in [
    (width: 390.0, scale: 1.0),
    (width: 320.0, scale: 2.0),
  ]) {
    testWidgets(
      'invoice and backend status at ${scenario.width} / ${scenario.scale}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(scenario.width, 844);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final service = SupabaseRestService(
          client: MockClient(
            (_) async => throw StateError('Unexpected network request'),
          ),
        );
        addTearDown(service.close);
        final orders = OrdersController(repository: _FixtureOrdersRepository());
        final commerce = CommerceController(service: service);
        final payment = PaymentController(
          repository: SupabasePaymentRepository(service: service),
          enabled: false,
        );
        addTearDown(orders.dispose);
        addTearDown(commerce.dispose);
        addTearDown(payment.dispose);
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scenario.scale)),
              child: child!,
            ),
            home: OrderDetailScreen(
              orderId: 'fixture-order',
              controller: orders,
              paymentController: payment,
              commerceController: commerce,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('ONG-FIXTURE-123456'), findsOneWidget);
        expect(find.text('Menunggu pembayaran'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('order-status-artwork-pending')),
          scenario.scale == 1.0 ? findsOneWidget : findsNothing,
        );
        final invoice = find.widgetWithText(OutlinedButton, 'Download nota');
        expect(invoice, findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(invoice);
        await tester.pumpAndSettle();
        expect(invoice.hitTestable(), findsOneWidget);
        expect(tester.widget<OutlinedButton>(invoice).onPressed, isNotNull);
      },
    );
  }
}

class _FixtureOrdersRepository implements OrdersRepository {
  @override
  Future<List<OrderSummary>> fetchOrders() async => [];

  @override
  Future<OrderDetail> fetchOrderDetail(String orderId) async =>
      OrderDetail.fromJson({
        'id': orderId,
        'invoice_number': 'ONG-FIXTURE-123456',
        'status': orderId == 'confirmed' ? 'processing' : 'pending',
        'payment_status': orderId == 'confirmed' ? 'paid' : 'pending',
        'subtotal': 3500,
        'shipping_cost': 5000,
        'total': 8500,
        'created_at': '2026-12-22T08:00:00Z',
      }, lines: []);
}
