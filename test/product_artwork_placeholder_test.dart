import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/core/widgets/product_artwork_placeholder.dart';

void main() {
  testWidgets('Editorial review WebPs decode at the registered size', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final name in const [
        'campaign-seller-essentials',
        'campaign-koleksi-hadiah',
        'campaign-bundling-pilihan',
        'campaign-saatnya-restock',
        'collection-seller-starter-kit',
        'collection-safe-shipping-kit',
        'collection-special-gift-kit',
      ]) {
        final bytes = await rootBundle.load(
          'assets/campaigns/$name-512-opt.webp',
        );
        final codec = await ui.instantiateImageCodec(
          Uint8List.sublistView(bytes),
        );
        try {
          final frame = await codec.getNextFrame();
          final dimensions = (frame.image.width, frame.image.height);
          frame.image.dispose();
          expect(dimensions, (512, 384), reason: name);
        } finally {
          codec.dispose();
        }
      }
    });
  });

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
            SizedBox.square(
              dimension: 44,
              child: ProductArtworkPlaceholder(
                productName: 'Thermal Shipping Label',
              ),
            ),
          ],
        ),
      ),
    );

    expect(find.byIcon(Icons.blur_on_rounded), findsOneWidget);
    expect(find.byIcon(Icons.mail_outline_rounded), findsOneWidget);
    expect(find.byIcon(Icons.print_outlined), findsOneWidget);
    expect(find.byIcon(Icons.sell_outlined), findsOneWidget);
  });
}
