import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/features/tools/courier_logo_ui08_preview.dart';

void main() {
  test(
    'All 6 UI-08 preview PNG files exist under assets/couriers_ui08_preview',
    () {
      for (final path in [
        CourierLogoUi08Preview.sicepat,
        CourierLogoUi08Preview.ide,
        CourierLogoUi08Preview.tiki,
        CourierLogoUi08Preview.spx,
        CourierLogoUi08Preview.wahana,
        CourierLogoUi08Preview.sentral,
      ]) {
        expect(File(path).existsSync(), isTrue, reason: 'Missing $path');
      }
    },
  );

  for (final size in const [
    Size(320, 844),
    Size(390, 844),
    Size(430, 932),
    Size(768, 1024),
    Size(1440, 900),
  ]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets(
        'CourierLogoUi08Preview renders cleanly at ${size.width.toInt()}x${size.height.toInt()} @ ${(scale * 100).toInt()}%',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light,
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: TextScaler.linear(scale),
                ),
                child: const CourierLogoUi08Preview(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.text('Perbandingan badge 52 × 40 dp vs 80 × 40 dp'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('Missing asset simulation falls back to neutral truck icons', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const CourierLogoUi08Preview(simulateMissingAssets: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.local_shipping_outlined), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
