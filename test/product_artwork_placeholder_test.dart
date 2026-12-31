import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/core/widgets/product_artwork_placeholder.dart';

void main() {
  testWidgets('product placeholders remain distinct without product photos', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Row(
          children: [
            SizedBox(
              width: 64,
              height: 64,
              child: ProductArtworkPlaceholder(productName: 'Bubble wrap'),
            ),
            SizedBox(
              width: 64,
              height: 64,
              child: ProductArtworkPlaceholder(productName: 'Bubble mailer'),
            ),
            SizedBox(
              width: 64,
              height: 64,
              child: ProductArtworkPlaceholder(
                productName: 'Printer Thermal Mini',
              ),
            ),
          ],
        ),
      ),
    );

    expect(find.byIcon(Icons.blur_on_rounded), findsOneWidget);
    expect(find.byIcon(Icons.mail_outline_rounded), findsOneWidget);
    expect(find.byIcon(Icons.print_outlined), findsOneWidget);
  });
}
