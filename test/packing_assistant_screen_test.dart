import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/features/packing/packing_assistant_screen.dart';
import 'package:ongkirin/features/packing/packing_rule_engine.dart';

void main() {
  test(
    '8 Packing WebP assets (3.7.6 + C.7) are staged under assets/packing',
    () {
      const files = [
        'assets/packing/edu-packing-protection-standard-cr01-rc1-256w.webp',
        'assets/packing/edu-packing-protection-extra-512w.webp',
        'assets/packing/edu-packing-protection-maximum-512w.webp',
        'assets/packing/edu-packing-fragile-exploded-cr02-rc1-512w.webp',
        'assets/packing/edu-packing-fragile-wrap-cr03-rc1-512w.webp',
        'assets/packing/edu-packing-fragile-fill-cr04-rc2-512w.webp',
        'assets/packing/edu-packing-fragile-seal-512w.webp',
        'assets/packing/edu-packing-fragile-label-512w.webp',
      ];
      for (final path in files) {
        expect(File(path).existsSync(), isTrue, reason: 'Missing $path');
      }
    },
  );

  testWidgets(
    'PackingAssistantScreen computes real recommendation and renders cleanly across viewports',
    (tester) async {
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
              child: const PackingAssistantScreen(),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Panduan ukuran kemasan'), findsOneWidget);
        expect(
          find.textContaining(PackingRecommendation.sizeOnlyNotice),
          findsWidgets,
        );
        expect(
          tester.takeException(),
          isNull,
          reason: 'PackingAssistant overflow at $size',
        );
      }
    },
  );

  testWidgets('Changing protection choice updates required buffer via engine', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const PackingAssistantScreen()),
    );
    await tester.pump();

    // Default: 20x15x10, fragile, extraProtection=true -> buffer 3 -> +6 per axis -> 26x21x16
    expect(find.textContaining('26 × 21 × 16 cm'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('protection-standard')));
    await tester.pump();

    // Standard: fragile, extraProtection=false -> buffer 2 -> +4 per axis -> 24x19x14
    expect(find.textContaining('24 × 19 × 14 cm'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
