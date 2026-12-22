import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/core/widgets/ongkirin_skeleton.dart';

void main() {
  Widget wrap(
    Widget child, {
    bool disableAnimations = false,
    double width = 390,
  }) {
    return MediaQuery(
      data: MediaQueryData(
        size: Size(width, 844),
        disableAnimations: disableAnimations,
      ),
      child: MaterialApp(home: Scaffold(body: child)),
    );
  }

  testWidgets(
    'product grid skeleton renders without overflow across viewports',
    (tester) async {
      for (final width in [320.0, 390.0, 768.0, 1440.0]) {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          wrap(
            const SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: OngkirinProductGridSkeleton(count: 4),
            ),
            width: width,
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull, reason: 'overflow at $width');
      }
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    },
  );

  testWidgets(
    'orders, detail, address, and shipping skeletons render cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        wrap(const OngkirinOrdersSkeleton(), disableAnimations: true),
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        wrap(const OngkirinOrderDetailSkeleton(), disableAnimations: true),
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        wrap(const OngkirinAddressListSkeleton(), disableAnimations: true),
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        wrap(
          const Padding(
            padding: EdgeInsets.all(16),
            child: OngkirinShippingResultsSkeleton(),
          ),
          disableAnimations: true,
        ),
      );
      expect(find.text('Sedang mencari tarif pengiriman'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('category strip skeleton pauses shimmer under reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(const OngkirinCategoryStripSkeleton(), disableAnimations: true),
    );
    await tester.pump();
    expect(find.byType(ShaderMask), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
