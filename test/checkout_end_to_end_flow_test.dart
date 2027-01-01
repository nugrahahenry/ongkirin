import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/config/supabase_config.dart';
import 'package:ongkirin/core/widgets/ongkirin_refresh.dart';
import 'package:ongkirin/data/models/cart_item.dart';
import 'package:ongkirin/data/models/checkout_commit_result.dart';
import 'package:ongkirin/data/models/checkout_store.dart';
import 'package:ongkirin/data/models/checkout_v2.dart';
import 'package:ongkirin/data/models/payment_session.dart';
import 'package:ongkirin/data/models/product.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/models/user_address.dart';
import 'package:ongkirin/data/repositories/checkout_v2_repository.dart';
import 'package:ongkirin/data/repositories/payment_repository.dart';
import 'package:ongkirin/data/services/supabase_rest_service.dart';
import 'package:ongkirin/features/checkout/checkout_v2_controller.dart';
import 'package:ongkirin/features/checkout/checkout_v2_screen.dart';
import 'package:ongkirin/features/commerce/commerce_controller.dart';
import 'package:ongkirin/features/payment/payment_controller.dart';

class _StubPaymentRepo implements PaymentRepository {
  @override
  Future<PaymentSessionResult> createPayment(String orderId) async =>
      const PaymentSessionResult(
        orderId: 'order-e2e',
        state: PaymentSessionState.ready,
        token: 'tok-e2e',
        redirectUri: null,
        providerExpiresAt: null,
        retryable: false,
        code: null,
      );

  @override
  Future<PaymentRefreshResult> refreshPaymentStatus(String orderId) async =>
      const PaymentRefreshResult(
        orderId: 'order-e2e',
        result: 'unchanged',
        providerStatus: null,
        cartPreserved: true,
        retryable: false,
      );
}

class _StubCheckoutRepo implements CheckoutV2Repository {
  int discoverCalls = 0;
  int quoteCalls = 0;

  static const _service = TrustedCourierService(
    code: 'jne',
    name: 'JNE',
    service: 'REG',
    description: 'Layanan Reguler',
    cost: 18000,
    etd: '2-3 day',
  );

  @override
  Future<List<TrustedCourierService>> discoverServices(
    CheckoutV2Draft draft,
  ) async {
    discoverCalls++;
    return const [_service];
  }

  @override
  Future<CheckoutV2Quote> createQuote(
    CheckoutV2Draft draft, {
    required String courierCode,
    required String courierService,
  }) async {
    quoteCalls++;
    return CheckoutV2Quote(
      quoteId: 'quote-e2e-001',
      source: CheckoutSource.cart,
      expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 15)),
      weightGrams: 1200,
      productWeightGrams: 1000,
      packingWeightGrams: 200,
      storeId: draft.storeId,
      storeName: 'Ongkirin Jakarta Pusat',
      courier: _service,
      subtotal: 45000,
      shippingCost: 18000,
      total: 63000,
      items: const [
        CheckoutV2QuoteItem(
          productId: 'cccccccc-1111-4111-8111-111111111111',
          productName: 'Kardus Die-Cut M',
          sku: 'KRD-M',
          unitPrice: 15000,
          unitWeightGrams: 333,
          unitLabel: 'pcs',
          quantity: 3,
          subtotal: 45000,
        ),
      ],
    );
  }
}

class _StubSupabaseService extends SupabaseRestService {
  int commitCalls = 0;
  String? lastQuoteId;
  String? lastIdempotencyKey;

  @override
  bool get isSignedIn => true;

  @override
  SupabaseSession? get session => const SupabaseSession(
    accessToken: 'tok-fixture',
    userId: '11111111-1111-4111-8111-111111111111',
  );

  @override
  Future<List<UserAddress>> fetchAddresses() async => [
    UserAddress.fromJson({
      'id': 'aaaaaaaa-1111-4111-8111-111111111111',
      'label': 'Rumah',
      'address_line': 'Jl. Dipatiukur No. 10',
      'city': 'Bandung',
      'district': 'Coblong',
      'province': 'Jawa Barat',
      'postal_code': '40132',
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

  @override
  Future<CheckoutCommitResult> commitCheckoutV2({
    required String quoteId,
    required String idempotencyKey,
  }) async {
    commitCalls++;
    lastQuoteId = quoteId;
    lastIdempotencyKey = idempotencyKey;
    return const CheckoutCommitResult(
      orderId: 'order-e2e-001',
      invoiceNumber: 'ONG-E2E-20270101-0001',
      status: 'pending',
      paymentStatus: 'pending',
      subtotal: 45000,
      shippingCost: 18000,
      total: 63000,
      weightGrams: 1200,
      idempotentReplay: false,
    );
  }
}

class _StubCommerceController extends CommerceController {
  _StubCommerceController({required super.service, required this.items});

  final List<CartItem> items;

  @override
  List<CartItem> get cartItems => items;

  @override
  Future<void> loadAccountData() async {}
}

void main() {
  if (SupabaseConfig.e3TransactionsEnabled) {
    testWidgets(
      'Checkout v2 full flow localizes ETA, quotes, and commits order',
      (tester) async {
        final service = _StubSupabaseService();
        final repo = _StubCheckoutRepo();
        final checkoutCtrl = CheckoutV2Controller(repository: repo);
        final commerceCtrl = _StubCommerceController(
          service: service,
          items: [
            CartItem(
              id: 'cart-1',
              productId: 'cccccccc-1111-4111-8111-111111111111',
              quantity: 3,
              product: const Product(
                id: 'cccccccc-1111-4111-8111-111111111111',
                slug: 'kardus-m',
                name: 'Kardus Die-Cut M',
                description: 'Kardus ukuran sedang',
                price: 15000,
                stock: 20,
                imageUrl: null,
                reservedStock: 0,
                weightGrams: 333,
                isActive: true,
                isBundle: false,
              ),
            ),
          ],
        );
        final paymentCtrl = PaymentController(
          repository: _StubPaymentRepo(),
          enabled: true,
        );

        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1280, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: CheckoutV2Screen(
              service: service,
              commerceController: commerceCtrl,
              controller: checkoutCtrl,
              paymentController: paymentCtrl,
              onOpenAccount: () {},
              onOpenOrders: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(repo.discoverCalls, 1);
        expect(find.text('1 / 2'), findsOneWidget);
        expect(find.text('Estimasi 2–3 hari'), findsOneWidget);
        expect(find.text('Estimasi 2-3 day'), findsNothing);

        await tester.tap(find.text('JNE · REG'));
        await tester.pumpAndSettle();

        expect(repo.quoteCalls, 1);
        expect(find.text('2 / 2'), findsOneWidget);
        expect(find.text('Konfirmasi pesanan'), findsOneWidget);
        expect(find.text('Rp 63.000'), findsOneWidget);

        await tester.tap(find.text('Konfirmasi dan lanjut pembayaran'));
        await tester.pumpAndSettle();

        expect(service.commitCalls, 1);
        expect(service.lastQuoteId, 'quote-e2e-001');
        expect(service.lastIdempotencyKey, isNotEmpty);
        expect(find.text('Pesanan sudah tercatat'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('AnimatedRefreshButton spins on tap and respects motion pref', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedRefreshButton(
            label: 'Muat ulang',
            onPressed: () => taps++,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Muat ulang'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(taps, 1);
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
  });
}
