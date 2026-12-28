import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/core/widgets/asset_artwork.dart';
import 'package:ongkirin/core/widgets/ongkirin_components.dart';
import 'package:ongkirin/data/models/order_detail.dart';

void main() {
  test('Batch 2 verified state WebP files exist and offline is removed', () {
    const expected = [
      'assets/states/state-empty-cart-512.webp',
      'assets/states/state-product-search-empty-512.webp',
      'assets/states/state-location-search-empty-512.webp',
      'assets/states/state-no-courier-512.webp',
      'assets/states/state-general-error-512.webp',
      'assets/states/state-payment-pending-512.webp',
      'assets/states/state-payment-success-512.webp',
    ];
    for (final path in expected) {
      expect(File(path).existsSync(), isTrue, reason: 'Missing $path');
    }
    expect(File('assets/states/state-offline-512.webp').existsSync(), isFalse);
  });

  testWidgets('EmptyState renders AssetArtwork and hides art at 200% scale', (
    tester,
  ) async {
    const viewports = <Size>[
      Size(1440, 900),
      Size(768, 1024),
      Size(430, 932),
      Size(390, 844),
      Size(320, 844),
    ];
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final size in viewports) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(size.width <= 320 ? 2.0 : 1.0),
            ),
            child: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: EmptyState(
                  title: 'Keranjang masih kosong',
                  message: 'Produk yang kamu tambahkan akan tampil di sini.',
                  icon: Icons.shopping_bag_outlined,
                  artworkAsset: 'assets/states/state-empty-cart-512.webp',
                  artworkLabel: 'Ilustrasi keranjang masih kosong',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      if (size.width <= 320) {
        expect(find.byType(AssetArtwork), findsNothing);
        expect(find.byIcon(Icons.shopping_bag_outlined), findsOneWidget);
      } else {
        expect(find.byType(AssetArtwork), findsOneWidget);
      }
      expect(
        tester.takeException(),
        isNull,
        reason: 'EmptyState overflow at $size',
      );
    }
  });

  test(
    'Verified OrderDetail classification keeps review distinct from paid/pending',
    () {
      final pendingKind = classifyOrderStatus(
        orderStatus: 'pending',
        paymentStatus: 'pending',
        fulfillmentReview: false,
        canResumePayment: true,
        cancellationConfirmed: false,
      );
      final paidKind = classifyOrderStatus(
        orderStatus: 'processing',
        paymentStatus: 'paid',
        fulfillmentReview: false,
        canResumePayment: false,
        cancellationConfirmed: false,
      );
      final reviewKind = classifyOrderStatus(
        orderStatus: 'processing',
        paymentStatus: 'paid',
        fulfillmentReview: true,
        canResumePayment: false,
        cancellationConfirmed: false,
      );
      final failedKind = classifyOrderStatus(
        orderStatus: 'pending',
        paymentStatus: 'failed',
        fulfillmentReview: false,
        canResumePayment: false,
        cancellationConfirmed: false,
      );

      expect(pendingKind, OrderStatusKind.pending);
      expect(paidKind, OrderStatusKind.paid);
      expect(reviewKind, OrderStatusKind.review);
      expect(failedKind, OrderStatusKind.review);
    },
  );
}
