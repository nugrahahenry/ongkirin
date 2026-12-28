import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/core/theme/ui_palette.dart';
import 'package:ongkirin/features/packing/packing_c7_corrective_preview.dart';

double _relativeLuminance(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double _contrastRatio(Color a, Color b) {
  final l1 = _relativeLuminance(a);
  final l2 = _relativeLuminance(b);
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

void main() {
  test('Selected C.7 preview WebP derivatives exist in isolated dir', () {
    for (final path in [
      PackingC7CorrectivePreview.cr01Standard256,
      PackingC7CorrectivePreview.cr02Exploded512,
      PackingC7CorrectivePreview.cr03Wrap512,
      PackingC7CorrectivePreview.cr04FillRc2512,
    ]) {
      expect(File(path).existsSync(), isTrue, reason: 'Missing $path');
    }
  });

  test(
    'Selected mint subtitle uses textSecondary meeting WCAG AA >= 4.5:1',
    () {
      final ratio = _contrastRatio(
        UiPalette.textSecondary,
        const Color(0xFFEAF7F2),
      );
      expect(ratio, greaterThanOrEqualTo(4.5));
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
        'PackingC7CorrectivePreview renders cleanly at ${size.width.toInt()}x${size.height.toInt()} / ${(scale * 100).toInt()}%',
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
                child: const PackingC7CorrectivePreview(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.text('Validasi placement CR-01 s/d CR-04 RC2'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('Selected tier semantics and missing-asset fallback work', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const PackingC7CorrectivePreview(simulateMissingAssets: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(find.byKey(const ValueKey('c7-tier-standard'))),
      matchesSemantics(
        isChecked: true,
        hasCheckedState: true,
        isInMutuallyExclusiveGroup: true,
        hasTapAction: true,
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Fallback diagram teks aktif'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Fallback diagram teks aktif'), findsOneWidget);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });
}
