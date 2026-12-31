import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/data/models/checkout_v2.dart';
import 'package:ongkirin/data/models/location_reference.dart';
import 'package:ongkirin/data/models/payment_session.dart';
import 'package:ongkirin/data/repositories/checkout_v2_repository.dart';
import 'package:ongkirin/data/repositories/payment_repository.dart';
import 'package:ongkirin/data/services/supabase_rest_service.dart';
import 'package:ongkirin/features/checkout/active_cart_checkout_panel.dart';
import 'package:ongkirin/features/checkout/checkout_v2_controller.dart';
import 'package:ongkirin/features/checkout/checkout_v2_screen.dart';
import 'package:ongkirin/features/commerce/commerce_controller.dart';
import 'package:ongkirin/features/payment/payment_controller.dart';
import 'package:ongkirin/features/payment/payment_screen.dart';

class _FakePaymentRepository implements PaymentRepository {
  final PaymentSessionResult session;
  PaymentRefreshResult? refresh;

  _FakePaymentRepository(this.session);

  @override
  Future<PaymentSessionResult> createPayment(String orderId) async => session;

  @override
  Future<PaymentRefreshResult> refreshPaymentStatus(String orderId) async =>
      refresh ??
      const PaymentRefreshResult(
        orderId: 'order-demo',
        result: 'unchanged',
        providerStatus: null,
        cartPreserved: true,
        retryable: false,
      );
}

class _FakeCheckoutV2Repository implements CheckoutV2Repository {
  @override
  Future<List<TrustedCourierService>> discoverServices(
    CheckoutV2Draft draft,
  ) async => const [];

  @override
  Future<CheckoutV2Quote> createQuote(
    CheckoutV2Draft draft, {
    required String courierCode,
    required String courierService,
  }) => throw UnimplementedError();
}

PaymentSessionResult _session(
  PaymentSessionState state, {
  String? token,
  Uri? redirectUri,
}) {
  return PaymentSessionResult(
    orderId: 'order-demo',
    state: state,
    token: token,
    redirectUri: redirectUri,
    providerExpiresAt: null,
    retryable: false,
    code: null,
  );
}

void main() {
  test('shipping picker uses only valid provider postal codes', () {
    for (final code in ['40135', 40135, ' 40135 ']) {
      expect(
        LocationReference.fromJson({'zip_code': code}).postalCode,
        '40135',
      );
    }
    for (final code in [null, '-', '1234', '123456', 'foo']) {
      expect(LocationReference.fromJson({'zip_code': code}).postalCode, isNull);
    }
  });

  for (final confirmation in ['applied', 'already_paid']) {
    testWidgets(
      'payment $confirmation shows the matching invoice and hides the payment link',
      (tester) async {
        final repo = _FakePaymentRepository(
          _session(
            PaymentSessionState.ready,
            token: 'fixture',
            redirectUri: Uri.parse(
              'https://app.sandbox.midtrans.com/snap/v4/redirection/test',
            ),
          ),
        );
        final controller = PaymentController(repository: repo, enabled: true);
        addTearDown(controller.dispose);
        var detail = false;
        var home = false;
        await tester.pumpWidget(
          MaterialApp(
            home: PaymentScreen(
              orderId: 'order-demo',
              total: 16500,
              invoiceNumber: 'ONG-CHECKOUT-1',
              controller: controller,
              onBackToOrder: () => detail = true,
              onBackToHome: () => home = true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(controller.canLaunch, isTrue);
        repo.refresh = PaymentRefreshResult(
          orderId: 'order-demo',
          result: confirmation,
          providerStatus: confirmation == 'applied' ? 'capture' : null,
          cartPreserved: false,
          retryable: false,
        );
        await controller.refreshStatus();
        await tester.pumpAndSettle();
        expect(controller.canLaunch, isFalse);
        expect(find.text('Buka Midtrans Sandbox'), findsNothing);
        expect(find.text('ONG-CHECKOUT-1'), findsOneWidget);
        expect(find.textContaining('settlement'), findsNothing);
        final link = find.text('Lihat detail pesanan');
        await tester.ensureVisible(link);
        await tester.pumpAndSettle();
        await tester.tap(link);
        expect(detail, isTrue);
        expect(home, isFalse);
      },
    );
  }
  testWidgets(
    'ActiveCartCheckoutPanel handles 320dp/390dp/1440dp at 200% text scale',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final width in [320.0, 390.0, 1440.0]) {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: Size(width, 844),
              textScaler: const TextScaler.linear(2.0),
            ),
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: ActiveCartCheckoutPanel(onOpenOrders: () {}),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'overflow at $width');
      }
    },
  );

  testWidgets('CheckoutV2Screen guest gate renders cleanly across viewports', (
    tester,
  ) async {
    final service = SupabaseRestService();
    final commerce = CommerceController(service: service);
    final checkout = CheckoutV2Controller(
      repository: _FakeCheckoutV2Repository(),
    );
    final payment = PaymentController(
      repository: _FakePaymentRepository(
        _session(PaymentSessionState.unavailable),
      ),
      enabled: false,
    );
    addTearDown(() {
      checkout.dispose();
      payment.dispose();
      commerce.dispose();
      service.close();
    });
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final width in [320.0, 390.0, 1440.0]) {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: Size(width, 844),
            textScaler: const TextScaler.linear(2.0),
          ),
          child: MaterialApp(
            home: CheckoutV2Screen(
              service: service,
              commerceController: commerce,
              controller: checkout,
              paymentController: payment,
              onOpenAccount: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Masuk untuk checkout'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'overflow at $width');
    }
  });

  testWidgets('PaymentScreen renders ready and verifying states cleanly', (
    tester,
  ) async {
    final readyPayment = PaymentController(
      repository: _FakePaymentRepository(
        _session(
          PaymentSessionState.ready,
          token: 'sandbox-token',
          redirectUri: Uri.parse(
            'https://app.sandbox.midtrans.com/snap/v4/redirection/x',
          ),
        ),
      ),
      enabled: true,
    );
    final verifyingPayment = PaymentController(
      repository: _FakePaymentRepository(_session(PaymentSessionState.unknown)),
      enabled: true,
    );
    addTearDown(readyPayment.dispose);
    addTearDown(verifyingPayment.dispose);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      MaterialApp(
        home: PaymentScreen(
          orderId: 'order-demo',
          controller: readyPayment,
          total: 138500,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Midtrans Sandbox'), findsOneWidget);
    expect(find.text('Sesi pembayaran siap'), findsOneWidget);
    expect(find.text('Buka Midtrans Sandbox'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Wide desktop @200% text scale with verifying state
    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(1440, 900),
          textScaler: TextScaler.linear(2.0),
        ),
        child: MaterialApp(
          home: PaymentScreen(
            orderId: 'order-demo',
            controller: verifyingPayment,
            total: 138500,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Memeriksa status pembayaran'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
