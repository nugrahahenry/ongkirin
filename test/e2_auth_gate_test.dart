import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/core/config/supabase_config.dart';
import 'package:ongkirin/data/models/cart_item.dart';
import 'package:ongkirin/data/models/order_summary.dart';
import 'package:ongkirin/data/models/product.dart';
import 'package:ongkirin/data/models/user_address.dart';
import 'package:ongkirin/data/services/supabase_rest_service.dart';
import 'package:ongkirin/features/commerce/commerce_controller.dart';

void main() {
  group('Supabase auth redirect gate', () {
    test('accepts approved HTTP redirect and removes callback state', () {
      final redirect = SupabaseConfig.parseAuthRedirect(
        'http://localhost:8080/#access_token=secret&state=callback',
      );

      expect(redirect, Uri.parse('http://localhost:8080/'));
    });

    test('rejects redirects with unsupported or missing origins', () {
      expect(SupabaseConfig.parseAuthRedirect('file://localhost/app'), isNull);
      expect(SupabaseConfig.parseAuthRedirect('/relative/path'), isNull);
      expect(
        SupabaseConfig.parseAuthRedirect('https://user:password@example.com'),
        isNull,
      );
    });
  });

  test('clears account-owned commerce state on session changes', () {
    final service = SupabaseRestService();
    final controller = CommerceController(service: service)
      ..products = [ProductFixture.product]
      ..addresses = [UserAddressFixture.address]
      ..cartItems = [CartItemFixture.item]
      ..orders = [OrderFixture.order]
      ..errorMessage = 'stale account error';

    controller.clearAccountData();

    expect(controller.products, hasLength(1));
    expect(controller.addresses, isEmpty);
    expect(controller.cartItems, isEmpty);
    expect(controller.orders, isEmpty);
    expect(controller.errorMessage, isNull);
    service.close();
  });
}

class ProductFixture {
  static const product = Product(
    id: 'product-1',
    name: 'Demo product',
    slug: 'demo-product',
    description: 'Synthetic fixture',
    price: 1000,
    stock: 5,
    imageUrl: null,
    isActive: true,
  );
}

class UserAddressFixture {
  static const address = UserAddress(
    id: 'address-1',
    label: 'Demo',
    recipientName: 'Synthetic user',
    phone: '0000000000',
    addressLine: 'Fixture address',
    district: null,
    city: 'Demo city',
    province: 'Demo province',
    postalCode: null,
    rajaOngkirLocationId: null,
    latitude: null,
    longitude: null,
    isDefault: false,
  );
}

class CartItemFixture {
  static const item = CartItem(
    id: 'cart-1',
    productId: 'product-1',
    quantity: 1,
    product: ProductFixture.product,
  );
}

class OrderFixture {
  static final order = OrderSummary(
    id: 'order-1',
    invoiceNumber: 'INV-DEMO',
    status: 'pending',
    paymentStatus: 'pending',
    subtotal: 1000,
    shippingCost: 0,
    total: 1000,
    courierName: null,
    courierService: null,
    courierEtd: null,
    recipientName: 'Synthetic user',
    shippingAddress: 'Fixture address',
    createdAt: DateTime.utc(2026, 1, 1),
  );
}
