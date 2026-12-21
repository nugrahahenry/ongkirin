import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/features/checkout/active_cart_checkout_panel.dart';

void main() {
  testWidgets('active cart checkout panel routes to pending orders', (
    tester,
  ) async {
    var openedOrders = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ActiveCartCheckoutPanel(
            onOpenOrders: () => openedOrders = true,
          ),
        ),
      ),
    );

    expect(
      find.text('Ada pesanan cart yang masih menunggu pembayaran.'),
      findsOneWidget,
    );
    expect(find.text('Buka pesanan pending'), findsOneWidget);

    await tester.tap(find.text('Buka pesanan pending'));
    expect(openedOrders, isTrue);
  });
}
