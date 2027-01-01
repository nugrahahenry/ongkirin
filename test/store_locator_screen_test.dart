import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/features/stores/store_locator_screen.dart';

void main() {
  testWidgets(
    'StoreLocatorScreen starts honest and empty, then sorts simulation points',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const StoreLocatorScreen()),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Lokasi toko sedang disiapkan'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Lokasi toko sedang disiapkan'), findsOneWidget);
      expect(find.text('Titik Referensi Jakarta (Simulasi)'), findsNothing);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(find.text('Titik Referensi Jakarta (Simulasi)'), findsOneWidget);
      expect(find.text('Terdekat'), findsOneWidget);

      await tester.tap(find.text('Surabaya'));
      await tester.pumpAndSettle();

      expect(find.text('Titik Referensi Surabaya (Simulasi)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [320.0, 390.0, 768.0, 1440.0]) {
    testWidgets('StoreLocatorScreen renders cleanly at ${width.toInt()}dp', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 900),
              textScaler: const TextScaler.linear(2.0),
            ),
            child: const StoreLocatorScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Lokasi Toko Ongkirin'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
