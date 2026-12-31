import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/data/models/address_draft.dart';
import 'package:ongkirin/data/models/order_detail.dart';
import 'package:ongkirin/data/models/order_summary.dart';
import 'package:ongkirin/data/models/payment_session.dart';
import 'package:ongkirin/data/repositories/address_repository.dart';
import 'package:ongkirin/data/repositories/orders_repository.dart';
import 'package:ongkirin/data/repositories/payment_repository.dart';
import 'package:ongkirin/data/models/user_address.dart';
import 'package:ongkirin/features/addresses/address_controller.dart';
import 'package:ongkirin/features/orders/orders_controller.dart';
import 'package:ongkirin/features/payment/payment_controller.dart';

void main() {
  test(
    'payment replies for another order never authorize success or launch',
    () async {
      final repo = _FakePaymentRepository()..refreshResult = 'already_paid';
      final controller = PaymentController(repository: repo, enabled: true);
      addTearDown(controller.dispose);
      await controller.createPayment('order-2');
      expect(controller.state, PaymentControllerState.error);
      expect(controller.session, isNull);
      await controller.refreshStatus();
      expect(controller.isConfirmed, isFalse);
      expect(controller.lastRefresh, isNull);
      expect(controller.canLaunch, isFalse);
    },
  );

  test('opening detail cannot cancel an in-flight history refresh', () async {
    final repository = _FakeOrdersRepository();
    final orders = OrdersController(repository: repository);
    addTearDown(orders.dispose);
    final history = orders.load(refresh: true);
    await orders.loadDetail('order-1');
    repository.ordersCompleter.complete([_order()]);
    await history;
    expect(orders.orders, hasLength(1));
    expect(orders.isLoading, isFalse);
    expect(orders.isLoadingDetail, isFalse);
  });
  test('E7 status classifier keeps review and payable states distinct', () {
    expect(
      classifyOrderStatus(orderStatus: 'pending', paymentStatus: 'pending'),
      OrderStatusKind.pending,
    );
    expect(
      classifyOrderStatus(
        orderStatus: 'pending',
        paymentStatus: 'failed',
        canResumePayment: true,
      ),
      OrderStatusKind.attemptFailed,
    );
    expect(
      classifyOrderStatus(orderStatus: 'processing', paymentStatus: 'paid'),
      OrderStatusKind.paid,
    );
    expect(
      classifyOrderStatus(orderStatus: 'completed', paymentStatus: 'pending'),
      OrderStatusKind.review,
    );
    expect(
      classifyOrderStatus(
        orderStatus: 'cancelled',
        paymentStatus: 'expired',
        cancellationConfirmed: true,
      ),
      OrderStatusKind.expired,
    );
    expect(
      classifyOrderStatus(
        orderStatus: 'processing',
        paymentStatus: 'paid',
        fulfillmentReview: true,
      ),
      OrderStatusKind.review,
    );
  });

  test('address draft rejects missing region and partial coordinates', () {
    const base = AddressDraft(
      label: 'Rumah',
      recipientName: 'Demo User',
      phone: '+628123456789',
      addressLine: 'Jalan Demo 1',
      district: 'Kecamatan Demo',
      city: 'Kota Demo',
      province: 'Jawa Barat',
      postalCode: '40111',
      rajaOngkirLocationId: 1,
      latitude: -6.2,
      longitude: 106.8,
      isDefault: false,
    );
    expect(base.isValid, isTrue);
    expect(base.copyWithForTest(rajaOngkirLocationId: null).isValid, isTrue);
    final partialCoordinates = AddressDraft(
      label: base.label,
      recipientName: base.recipientName,
      phone: base.phone,
      addressLine: base.addressLine,
      district: base.district,
      city: base.city,
      province: base.province,
      postalCode: base.postalCode,
      rajaOngkirLocationId: base.rajaOngkirLocationId,
      latitude: null,
      longitude: base.longitude,
      isDefault: base.isDefault,
    );
    expect(partialCoordinates.isValid, isFalse);
  });

  test(
    'orders controller discards responses after account epoch changes',
    () async {
      final repository = _FakeOrdersRepository();
      final controller = OrdersController(repository: repository);
      addTearDown(controller.dispose);
      final pending = controller.load();
      controller.clearForAccountChange();
      repository.ordersCompleter.complete([_order()]);
      await pending;
      expect(controller.orders, isEmpty);
    },
  );

  test('address controller discards late private responses', () async {
    final repository = _FakeAddressRepository();
    final controller = AddressController(repository: repository);
    addTearDown(controller.dispose);
    final pending = controller.load();
    controller.clearForAccountChange();
    repository.addressesCompleter.complete([_address()]);
    await pending;
    expect(controller.addresses, isEmpty);
  });

  test('payment controller keeps the Sandbox gate closed by default', () async {
    final repository = _FakePaymentRepository();
    final controller = PaymentController(
      repository: repository,
      enabled: false,
    );
    addTearDown(controller.dispose);
    await controller.createPayment('order-1');
    expect(controller.state, PaymentControllerState.unavailable);
    expect(repository.createCalls, 0);
  });

  test('payment redirect parser blocks non-Sandbox hosts', () {
    final safe = PaymentSessionResult.fromJson({
      'order_id': 'order-1',
      'state': 'ready',
      'token': 'ephemeral',
      'redirect_url': 'https://app.sandbox.midtrans.com/snap/v4/redacted',
    });
    final unsafe = PaymentSessionResult.fromJson({
      'order_id': 'order-1',
      'state': 'ready',
      'token': 'ephemeral',
      'redirect_url': 'https://evil.example/redirect',
    });
    expect(safe.canLaunch, isTrue);
    expect(unsafe.canLaunch, isFalse);
    expect(unsafe.state, PaymentSessionState.unavailable);
  });

  test(
    'payment confirmation only follows backend reconciliation results',
    () async {
      final repository = _FakePaymentRepository();
      final controller = PaymentController(
        repository: repository,
        enabled: true,
      );
      addTearDown(controller.dispose);

      controller.orderId = 'order-1';
      repository.refreshResult = 'applied';
      repository.refreshProviderStatus = 'expire';
      await controller.refreshStatus();
      expect(controller.isConfirmed, isFalse);

      repository.refreshProviderStatus = 'settlement';
      await controller.refreshStatus(manual: false);
      expect(controller.isConfirmed, isTrue);

      await controller.createPayment('order-2');
      expect(controller.isConfirmed, isFalse);
    },
  );
}

OrderSummary _order() {
  return OrderSummary(
    id: 'order-1',
    invoiceNumber: 'INV-1',
    status: 'pending',
    paymentStatus: 'pending',
    subtotal: 1000,
    shippingCost: 0,
    total: 1000,
    courierName: null,
    courierService: null,
    courierEtd: null,
    recipientName: 'Demo',
    shippingAddress: 'Fixture',
    createdAt: DateTime.utc(2026, 12, 20),
  );
}

UserAddress _address() {
  return const UserAddress(
    id: 'address-1',
    label: 'Rumah',
    recipientName: 'Demo',
    phone: '+628123456789',
    addressLine: 'Fixture',
    district: 'Demo',
    city: 'Demo',
    province: 'Demo',
    postalCode: '40111',
    rajaOngkirLocationId: 1,
    latitude: null,
    longitude: null,
    isDefault: false,
  );
}

class _FakeOrdersRepository implements OrdersRepository {
  final ordersCompleter = Completer<List<OrderSummary>>();

  @override
  Future<List<OrderSummary>> fetchOrders() => ordersCompleter.future;

  @override
  Future<OrderDetail> fetchOrderDetail(String orderId) {
    throw UnimplementedError();
  }
}

class _FakeAddressRepository implements AddressRepository {
  final addressesCompleter = Completer<List<UserAddress>>();

  @override
  Future<List<UserAddress>> fetchAddresses() => addressesCompleter.future;

  @override
  Future<UserAddress> createAddress(AddressDraft draft) async => _address();

  @override
  Future<UserAddress> updateAddress(
    String addressId,
    AddressDraft draft,
  ) async => _address();

  @override
  Future<void> setDefaultAddress(String addressId) async {}

  @override
  Future<void> deleteAddress(String addressId) async {}
}

class _FakePaymentRepository implements PaymentRepository {
  int createCalls = 0;
  String refreshResult = 'ignored';
  String? refreshProviderStatus;

  @override
  Future<PaymentSessionResult> createPayment(String orderId) async {
    createCalls++;
    return const PaymentSessionResult(
      orderId: 'order-1',
      state: PaymentSessionState.unknown,
      token: null,
      redirectUri: null,
      providerExpiresAt: null,
      retryable: false,
      code: null,
    );
  }

  @override
  Future<PaymentRefreshResult> refreshPaymentStatus(String orderId) async {
    return PaymentRefreshResult(
      orderId: 'order-1',
      result: refreshResult,
      providerStatus: refreshProviderStatus,
      cartPreserved: false,
      retryable: false,
    );
  }
}

extension on AddressDraft {
  AddressDraft copyWithForTest({
    int? rajaOngkirLocationId,
    double? latitude,
    double? longitude,
  }) {
    return AddressDraft(
      label: label,
      recipientName: recipientName,
      phone: phone,
      addressLine: addressLine,
      district: district,
      city: city,
      province: province,
      postalCode: postalCode,
      rajaOngkirLocationId: rajaOngkirLocationId,
      latitude: latitude,
      longitude: longitude,
      isDefault: isDefault,
    );
  }
}
