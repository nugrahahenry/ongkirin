import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/widgets/asset_artwork.dart';

void main() {
  testWidgets(
    'AssetArtwork uses neutral loading placeholder before first frame, not error fallback',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 120,
              height: 120,
              child: AssetArtwork(
                assetPath:
                    'assets/packing/edu-packing-protection-standard-cr01-rc1-256w.webp',
                semanticLabel: 'Ilustrasi standar',
                fallbackBuilder: (_) => const Text('ERROR_FALLBACK'),
              ),
            ),
          ),
        ),
      );

      // Invoke Image.frameBuilder directly to verify frame == null shows loading,
      // not error fallback.
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.excludeFromSemantics, isTrue);

      final ctx = tester.element(find.byType(Image));
      final loadingWidget = image.frameBuilder!(
        ctx,
        const Text('DECODED_FRAME'),
        null,
        false,
      );
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: loadingWidget)));
      expect(
        find.byKey(const ValueKey('asset-artwork-loading')),
        findsOneWidget,
      );
      expect(find.text('ERROR_FALLBACK'), findsNothing);

      final decodedWidget = image.frameBuilder!(
        ctx,
        const Text('DECODED_FRAME'),
        0,
        false,
      );
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: decodedWidget)));
      expect(find.text('DECODED_FRAME'), findsOneWidget);
    },
  );

  testWidgets(
    'AssetArtwork uses fallbackBuilder for missing path and actual error',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AssetArtwork(
              assetPath: null,
              semanticLabel: 'Fallback icon',
              fallbackBuilder: (_) => const Text('MISSING_FALLBACK'),
            ),
          ),
        ),
      );
      expect(find.text('MISSING_FALLBACK'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AssetArtwork(
              assetPath: 'assets/packing/__does_not_exist__.webp',
              semanticLabel: 'Broken image',
              fallbackBuilder: (_) => const Text('ACTUAL_ERROR_FALLBACK'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('ACTUAL_ERROR_FALLBACK'), findsOneWidget);
    },
  );

  testWidgets('AssetArtwork emits exactly one semantic label (no duplication)', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AssetArtwork(
            assetPath:
                'assets/packing/edu-packing-protection-standard-cr01-rc1-256w.webp',
            semanticLabel: 'Ilustrasi kardus standar',
            fallbackBuilder: (_) => const Icon(Icons.inventory_2_outlined),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('Ilustrasi kardus standar'), findsOneWidget);
    handle.dispose();
  });
}
