import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/data/models/checkout_v2.dart';
import 'package:ongkirin/data/repositories/checkout_v2_repository.dart';
import 'package:ongkirin/features/checkout/checkout_v2_controller.dart';

void main() {
  const addressId = '11111111-1111-4111-8111-111111111111';
  const storeId = '22222222-2222-4222-8222-222222222222';
  const productId = '33333333-3333-4333-8333-333333333333';

  CheckoutV2Draft draft({String address = addressId}) {
    return CheckoutV2Draft(
      source: CheckoutSource.cart,
      addressId: address,
      storeId: storeId,
      lines: const [CheckoutV2Line(productId: productId, quantity: 2)],
      courierCode: 'jne',
      courierService: 'REG',
    );
  }

  CheckoutV2Quote quote() {
    return CheckoutV2Quote.fromJson({
      'quote_id': '44444444-4444-4444-8444-444444444444',
      'checkout_source': 'cart',
      'expires_at': '2099-01-01T00:00:00Z',
      'items': [
        {
          'product_id': productId,
          'product_name': 'Kardus M',
          'sku': 'PKG-002',
          'unit_price': 50000,
          'unit_weight_grams': 1000,
          'unit_label': 'pcs',
          'quantity': 2,
          'subtotal': 100000,
        },
      ],
      'product_weight_grams': 2000,
      'packing_weight_grams': 100,
      'weight_grams': 2100,
      'store': {'id': storeId, 'name': 'Demo Store'},
      'courier': {
        'code': 'jne',
        'name': 'JNE',
        'service': 'REG',
        'description': 'Reguler',
        'cost': 19000,
        'etd': '2-3',
      },
      'subtotal': 100000,
      'shipping_cost': 19000,
      'total': 119000,
    });
  }

  test('draft payload contains only the v2 trusted context fields', () {
    final payload = draft().toJson();
    expect(
      payload.keys,
      containsAll(<String>[
        'checkout_source',
        'address_id',
        'store_id',
        'items',
        'courier_code',
        'courier_service',
      ]),
    );
    expect(payload.keys, isNot(contains('user_id')));
    expect(payload.keys, isNot(contains('total')));
    expect(payload.keys, isNot(contains('weight_grams')));
    expect(draft(address: 'legacy-id').isValid, isFalse);
  });

  test('quote parser blocks missing snapshot and inconsistent total', () {
    final value = quote();
    expect(value.matches(draft()), isTrue);
    expect(value.isExpired, isFalse);

    expect(
      () => CheckoutV2Quote.fromJson({
        'quote_id': 'q',
        'checkout_source': 'cart',
        'expires_at': '2099-01-01T00:00:00Z',
        'store': {'id': storeId},
        'courier': {'code': 'jne', 'service': 'REG', 'cost': 19000},
        'subtotal': 100000,
        'shipping_cost': 19000,
        'total': 1,
      }),
      throwsFormatException,
    );
  });

  test(
    'controller ignores service response after draft revision changes',
    () async {
      final repository = _FakeCheckoutV2Repository();
      final controller = CheckoutV2Controller(repository: repository);
      addTearDown(controller.dispose);
      controller.setDraft(draft());
      final pending = controller.discoverServices();

      controller.setDraft(
        draft(address: '55555555-5555-4555-8555-555555555555'),
      );
      repository.servicesCompleter.complete(const [
        TrustedCourierService(code: 'jne', name: 'JNE', service: 'REG'),
      ]);
      await pending;

      expect(controller.services, isEmpty);
      expect(controller.state, CheckoutV2State.editing);
    },
  );

  test(
    'controller accepts only a matching, unexpired quote for review',
    () async {
      final repository = _FakeCheckoutV2Repository()
        ..serviceResult = const [
          TrustedCourierService(code: 'jne', name: 'JNE', service: 'REG'),
        ]
        ..quoteResult = quote();
      final controller = CheckoutV2Controller(repository: repository);
      addTearDown(controller.dispose);
      controller.setDraft(draft());
      await controller.discoverServices();
      await controller.createQuote(courierCode: 'jne', courierService: 'REG');

      expect(controller.state, CheckoutV2State.reviewReady);
      expect(controller.canReview, isTrue);
      expect(controller.quote?.total, 119000);
    },
  );
}

class _FakeCheckoutV2Repository implements CheckoutV2Repository {
  final servicesCompleter = Completer<List<TrustedCourierService>>();
  List<TrustedCourierService> serviceResult = const [];
  CheckoutV2Quote? quoteResult;

  @override
  Future<List<TrustedCourierService>> discoverServices(CheckoutV2Draft draft) {
    if (serviceResult.isNotEmpty) return Future.value(serviceResult);
    return servicesCompleter.future;
  }

  @override
  Future<CheckoutV2Quote> createQuote(
    CheckoutV2Draft draft, {
    required String courierCode,
    required String courierService,
  }) async {
    return quoteResult!;
  }
}
