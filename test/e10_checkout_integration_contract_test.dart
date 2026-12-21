import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/data/models/checkout_commit_result.dart';
import 'package:ongkirin/data/models/checkout_v2.dart';

void main() {
  const addressId = '11111111-1111-4111-8111-111111111111';
  const storeId = '22222222-2222-4222-8222-222222222222';
  const productId = '33333333-3333-4333-8333-333333333333';

  test(
    'checkout context can discover services before a courier is selected',
    () {
      const draft = CheckoutV2Draft(
        source: CheckoutSource.cart,
        addressId: addressId,
        storeId: storeId,
        lines: [CheckoutV2Line(productId: productId, quantity: 1)],
        courierCode: '',
        courierService: '',
      );

      expect(draft.isContextValid, isTrue);
      expect(draft.isValid, isFalse);
      expect(draft.validationErrors, contains('Kurir belum dipilih.'));
    },
  );

  test(
    'checkout commit response preserves server totals and replay marker',
    () {
      final result = CheckoutCommitResult.fromJson({
        'order_id': addressId,
        'invoice_number': 'ONG-E3-DEMO',
        'status': 'pending',
        'payment_status': 'pending',
        'subtotal': 119500,
        'shipping_cost': 19000,
        'total': 138500,
        'weight_grams': 3340,
        'idempotent_replay': true,
      });

      expect(result.total, 138500);
      expect(result.weightGrams, 3340);
      expect(result.idempotentReplay, isTrue);
    },
  );
}
