import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/core/config/supabase_config.dart';
import 'package:ongkirin/data/models/cart_item.dart';
import 'package:ongkirin/data/models/order_summary.dart';
import 'package:ongkirin/data/models/product.dart';
import 'package:ongkirin/data/models/user_address.dart';
import 'package:ongkirin/data/services/supabase_rest_service.dart';
import 'package:ongkirin/features/commerce/commerce_controller.dart';
import 'package:ongkirin/features/auth/auth_screen.dart';

void main() {
  testWidgets('auth screen switches login and registration safely', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final service = SupabaseRestService();
    addTearDown(service.close);
    await tester.pumpWidget(MaterialApp(home: AuthScreen(service: service)));

    expect(find.text('Masuk ke Ongkirin'), findsOneWidget);
    expect(find.text('Lanjutkan dengan Google'), findsOneWidget);
    expect(find.text('UI saja'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Masuk'), findsOneWidget);

    await tester.tap(find.text('Lanjutkan dengan Google'));
    await tester.pump();
    expect(
      find.text('Login Google belum dikonfigurasi untuk aplikasi ini.'),
      findsOneWidget,
    );

    // Trigger validation errors in Login mode, then switch to Register and confirm
    // no stale error text migrates onto the wrong field.
    final loginBtn = find.widgetWithText(FilledButton, 'Masuk');
    await tester.ensureVisible(loginBtn);
    await tester.tap(loginBtn);
    await tester.pumpAndSettle();
    expect(find.text('Masukkan email yang valid.'), findsOneWidget);

    final switchToRegister = find.text('Belum punya akun? Daftar');
    await tester.ensureVisible(switchToRegister);
    await tester.pumpAndSettle();
    await tester.tap(switchToRegister);
    await tester.pumpAndSettle();

    expect(find.text('Masukkan email yang valid.'), findsNothing);
    expect(find.text('Password minimal 6 karakter.'), findsNothing);
    expect(find.text('Nama lengkap'), findsOneWidget);
    expect(find.text('Info & Bantuan'), findsOneWidget);
    expect(find.text('Tentang Ongkirin'), findsOneWidget);
    expect(find.text('Kekuatan password'), findsOneWidget);
    expect(find.text('Belum diisi'), findsOneWidget);

    final createBtn = find.widgetWithText(FilledButton, 'Buat akun');
    await tester.scrollUntilVisible(
      createBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(createBtn);
    await tester.pumpAndSettle();
    expect(find.text('Nama belum diisi.'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.widgetWithText(TextFormField, 'Nama lengkap'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama lengkap'),
      'b@ngs4t test',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'Aman!2026',
    );
    await tester.pump();
    expect(find.text('Sangat kuat'), findsOneWidget);

    await tester.scrollUntilVisible(
      createBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(createBtn);
    await tester.pumpAndSettle();
    expect(
      find.text('Gunakan nama yang sopan tanpa kata kasar.'),
      findsOneWidget,
    );
  });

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
