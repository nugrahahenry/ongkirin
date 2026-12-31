import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/data/models/cart_item.dart';
import 'package:ongkirin/data/models/product.dart';
import 'package:ongkirin/data/services/supabase_rest_service.dart';
import 'package:ongkirin/features/commerce/cart_screen.dart';
import 'package:ongkirin/features/commerce/commerce_controller.dart';

class _Shop extends SupabaseRestService {
  @override
  bool get isSignedIn => true;
  int quantity = 1;
  bool fail = false;
  Completer<List<CartItem>>? waiting;

  List<CartItem> get items => [
    if (quantity > 0)
      CartItem(
        id: 'row',
        productId: 'sku',
        quantity: quantity,
        product: const Product(
          id: 'sku',
          name: 'Bubble mailer',
          slug: 'mailer',
          description: '',
          price: 3400,
          stock: 5,
          reservedStock: 3,
          hasReservedStockField: true,
          imageUrl: null,
          isActive: true,
        ),
      ),
  ];
  @override
  Future<List<CartItem>> fetchCart() async => waiting?.future ?? items;
  @override
  Future<void> updateCartQuantity({
    required String cartItemId,
    required int quantity,
  }) async {
    if (fail) throw const SupabaseRestException('Stok berubah');
    this.quantity = quantity;
  }

  @override
  Future<void> removeFromCart(String cartItemId) async {
    quantity = 0;
  }
}

void main() {
  late _Shop service;
  late CommerceController controller;
  setUp(() {
    service = _Shop();
    controller = CommerceController(service: service);
  });
  tearDown(() {
    controller.dispose();
    service.close();
  });
  test('Signing out discards an in-flight cart response', () async {
    service.waiting = Completer();
    final reading = controller.refreshCart();
    controller.clearAccountData();
    service.waiting!.complete(service.items);
    await reading;
    expect(controller.cartItems, isEmpty);
    expect(controller.isLoading, isFalse);
  });
  testWidgets(
    'Cart respects reserved quantity and confirms removal at 320px and 200%',
    (tester) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 844),
              textScaler: TextScaler.linear(2),
            ),
            child: CartScreen(controller: controller, onOpenAccount: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      final add = find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == 'Tambah jumlah',
      );
      final minus = find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == 'Kurangi jumlah',
      );
      expect(tester.widget<IconButton>(minus).onPressed, isNull);
      await tap(add);
      expect(controller.cart.subtotal, 6800);
      expect(tester.widget<IconButton>(add).onPressed, isNull);
      service.fail = true;
      await tap(minus);
      expect(controller.errorMessage, 'Stok berubah');
      expect(find.text('Stok berubah'), findsOneWidget);
      expect(service.quantity, 2);
      service.fail = false;
      await tap(minus);
      expect(service.quantity, 1);
      await tap(find.byTooltip('Hapus produk'));
      await tap(find.text('Batal'));
      expect(service.quantity, 1);
      await tap(find.byTooltip('Hapus produk'));
      await tap(find.text('Hapus'));
      expect(find.text('Keranjang masih kosong'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
