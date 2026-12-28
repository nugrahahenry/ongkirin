import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/data/models/order_detail.dart';
import 'package:ongkirin/features/admin/presentation/admin_preview_state.dart';

void main() {
  test('admin requires complete valid stock and reservation', () {
    expect(adminAvailableQuantity(10, 3), 7);
    expect(adminAvailableQuantity(0, 0), 0);
    expect(adminAvailableQuantity(10, null), isNull);
    expect(adminAvailableQuantity(null, 0), isNull);
    expect(adminAvailableQuantity(4, 5), isNull);
    expect(adminAvailableQuantity(4, -1), isNull);
    expect(adminAvailableQuantity(-1, 0), isNull);
  });

  test('local target may not undercut held reservations', () {
    expect(
      adminTargetWithinReservation(stock: 10, reserved: 3, target: 2),
      isFalse,
    );
    expect(
      adminTargetWithinReservation(stock: 10, reserved: 3, target: 3),
      isTrue,
    );
    expect(
      adminTargetWithinReservation(stock: 10, reserved: null, target: 3),
      isFalse,
    );
    expect(
      adminTargetWithinReservation(stock: 10, reserved: 3, target: 2147483648),
      isFalse,
    );
  });

  test('nonready state cannot carry data and zero is a ready value', () {
    expect(const AdminReadState<int>.denied().value, isNull);
    expect(const AdminReadState<int>.unavailable().value, isNull);
    expect(const AdminReadState<int>.loading().value, isNull);
    expect(const AdminReadState<int>.empty().value, isNull);
    expect(const AdminReadState<int>.error().value, isNull);
    expect(const AdminReadState<int>.ready(0).value, 0);
  });

  test('strict numeric parsers reject decimals, negatives, and text', () {
    expect(parseStrictNonNegativeInt('0'), 0);
    expect(parseStrictNonNegativeInt('15000'), 15000);
    expect(parseStrictNonNegativeInt('12.5'), isNull);
    expect(parseStrictNonNegativeInt('-1'), isNull);
    expect(parseStrictNonNegativeInt('abc'), isNull);
    expect(parseStrictNonNegativeInt(''), isNull);
    expect(parseStrictPositiveInt('0'), isNull);
    expect(parseStrictPositiveInt('1'), 1);
    expect(parseStrictPositiveInt('250'), 250);
  });

  test('reference catalog has 30 SKUs with unknown inventory fields', () {
    expect(kAdminReferenceCatalog, hasLength(30));
    expect(kAdminReferenceCatalog.map((e) => e.sku).toSet(), hasLength(30));
    for (final item in kAdminReferenceCatalog) {
      expect(item.price, isNull);
      expect(item.weightGrams, isNull);
      expect(item.stock, isNull);
      expect(item.reservedStock, isNull);
      expect(item.isActive, isNull);
      expect(item.availableQuantity, isNull);
    }
  });

  test('draft validation enforces required fields and HTTPS URLs', () {
    final invalid = validateAdminProductDraft(
      name: '',
      sku: '',
      slug: '',
      category: '',
      priceRaw: '12.5',
      weightRaw: '0',
      imageUrl: 'http://insecure.example/a.png',
      isCreateMode: true,
    );
    expect(invalid.isValid, isFalse);
    expect(
      invalid.fieldErrors.keys,
      containsAll([
        'name',
        'sku',
        'slug',
        'category',
        'price',
        'weight',
        'imageUrl',
      ]),
    );

    final validCreate = validateAdminProductDraft(
      name: 'Kardus XL',
      sku: 'PKG-031',
      slug: 'kardus-xl',
      category: 'Kemasan',
      priceRaw: '0',
      weightRaw: '1',
      imageUrl: '',
      isCreateMode: true,
    );
    expect(validCreate.isValid, isTrue);

    final validEdit = validateAdminProductDraft(
      name: 'Kardus S',
      sku: '',
      slug: '',
      category: 'Kemasan',
      priceRaw: '5000',
      weightRaw: '150',
      imageUrl: 'https://example.supabase.co/storage/v1/object/public/x.webp',
      isCreateMode: false,
    );
    expect(validEdit.isValid, isTrue);
  });

  test('order scenarios preserve shared classifyOrderStatus parity', () {
    final byId = {for (final s in kAdminOrderScenarios) s.id: s};
    expect(byId['review_flag']!.statusKind, OrderStatusKind.review);
    expect(byId['review_flag']!.statusGroup, OrderStatusGroup.review);
    expect(byId['pending_payment']!.statusKind, OrderStatusKind.pending);
    expect(
      byId['attempt_failed_resumable']!.statusKind,
      OrderStatusKind.attemptFailed,
    );
    expect(byId['attempt_failed_unknown']!.statusKind, OrderStatusKind.review);
    expect(byId['paid_processing']!.statusKind, OrderStatusKind.paid);
    expect(byId['completed']!.statusKind, OrderStatusKind.completed);
    expect(byId['cancelled_confirmed']!.statusKind, OrderStatusKind.cancelled);
    expect(byId['expired_confirmed']!.statusKind, OrderStatusKind.expired);
    expect(
      byId['contradictory_unverified']!.statusKind,
      OrderStatusKind.review,
    );
  });
}
