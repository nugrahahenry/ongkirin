import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/core/config/supabase_config.dart';
import 'package:ongkirin/core/formatting/formatters.dart';
import 'package:ongkirin/data/models/checkout_v2.dart';
import 'package:ongkirin/data/models/cart_item.dart';
import 'package:ongkirin/data/models/product.dart';
import 'package:ongkirin/data/models/user_address.dart';
import 'package:ongkirin/data/models/checkout_store.dart';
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

class _LocalService extends SupabaseRestService {
  @override
  bool get isSignedIn => true;
  @override
  Future<List<UserAddress>> fetchAddresses() async => [
    UserAddress.fromJson({
      'id': 'aaaaaaaa-1111-4111-8111-111111111111',
      'label': 'Rumah',
      'address_line': 'Blok Anggrek, lantai dua',
      'city': 'Bandung',
      'district': 'Coblong',
      'province': 'Jawa Barat',
      'is_default': true,
    }),
  ];
  @override
  Future<List<CheckoutStore>> fetchActiveCheckoutStores() async => [
    CheckoutStore.fromJson({
      'id': 'bbbbbbbb-1111-4111-8111-111111111111',
      'name': 'Ongkirin Jakarta Pusat',
      'city': 'Jakarta Pusat',
      'district': 'Gambir',
      'province': 'DKI Jakarta',
    }),
  ];
}

const _courier = TrustedCourierService(
  code: 'jne',
  name: 'JNE',
  service: 'REG',
  cost: 15000,
  etd: '2-3',
);

class _QuoteRetry extends _FakeCheckoutV2Repository {
  int attempts = 0;
  @override
  Future<List<TrustedCourierService>> discoverServices(
    CheckoutV2Draft draft,
  ) async => [
    _courier,
    for (final id in ['A', 'B', 'C'])
      TrustedCourierService(
        name: 'Kurir pilihan $id',
        code: id,
        service: 'REG',
      ),
  ];
  @override
  Future<CheckoutV2Quote> createQuote(
    CheckoutV2Draft draft, {
    required String courierCode,
    required String courierService,
  }) async {
    if (++attempts == 1) {
      throw const SupabaseRestException('upstream', statusCode: 502);
    }
    return CheckoutV2Quote(
      quoteId: 'fixture',
      source: CheckoutSource.cart,
      expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 10)),
      items: [
        CheckoutV2QuoteItem(
          productId: draft.lines.single.productId,
          productName: 'Kardus Kirim',
          sku: null,
          unitPrice: 4500,
          unitWeightGrams: 100,
          unitLabel: null,
          quantity: 2,
          subtotal: 9000,
        ),
      ],
      productWeightGrams: 200,
      packingWeightGrams: 10,
      weightGrams: 210,
      storeId: draft.storeId,
      storeName: 'Ongkirin Jakarta Pusat',
      courier: _courier,
      subtotal: 9000,
      shippingCost: 16000,
      total: 25000,
    );
  }
}

void main() {
  if (SupabaseConfig.e3TransactionsEnabled) {
    for (final width in [320.0, 390.0, 1024.0]) {
      testWidgets(
        'Courier retry displays the confirmed rate and leaves payment untouched at $width',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 844);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final service = _LocalService();
          const id = 'cccccccc-1111-4111-8111-111111111111';
          final commerce = CommerceController(service: service)
            ..cartItems = [
              const CartItem(
                id: 'fixture',
                productId: id,
                quantity: 2,
                product: Product(
                  id: id,
                  sku: 'PKG-001',
                  name: 'Kardus Kirim',
                  slug: 'box',
                  description: '',
                  price: 4500,
                  stock: 3,
                  imageUrl: null,
                  isActive: true,
                ),
              ),
            ];
          final repo = _QuoteRetry();
          final checkout = CheckoutV2Controller(repository: repo);
          final payment = PaymentController(
            repository: _FakePaymentRepository(
              _session(PaymentSessionState.unavailable),
            ),
            enabled: false,
          );
          addTearDown(() {
            commerce.dispose();
            service.close();
            checkout.dispose();
            payment.dispose();
          });
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 844),
                  textScaler: TextScaler.linear(width == 320 ? 2 : 1),
                ),
                child: CheckoutV2Screen(
                  service: service,
                  commerceController: commerce,
                  controller: checkout,
                  paymentController: payment,
                  onOpenAccount: () {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          Future<void> press(Finder target) async {
            await Scrollable.ensureVisible(
              tester.element(target),
              alignment: .45,
            );
            await tester.pumpAndSettle();
            await tester.tap(target);
            await tester.pumpAndSettle();
          }

          expect(find.text('Ongkirin Jakarta Pusat'), findsOneWidget);
          await press(find.text('Lihat semua 4 layanan'));
          expect(find.textContaining('Kurir pilihan C'), findsOneWidget);
          await press(find.text('JNE · REG'));
          expect(find.textContaining('sedang sibuk'), findsOneWidget);
          expect(find.text('Ringkasan pembayaran'), findsNothing);
          await press(find.text('Coba lagi'));
          expect(repo.attempts, 2);
          expect(find.textContaining('Tarif berubah.'), findsOneWidget);
          expect(find.textContaining('sedang sibuk'), findsNothing);
          expect(find.text(OngkirinFormatters.idr(15000)), findsNothing);
          await tester.scrollUntilVisible(
            find.text('Ringkasan pembayaran'),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(find.text(OngkirinFormatters.idr(25000)), findsOneWidget);
          expect(find.text('Konfirmasi dan lanjut pembayaran'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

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
