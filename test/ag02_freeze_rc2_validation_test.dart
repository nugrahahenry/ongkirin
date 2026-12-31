import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show CheckedState;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/config/supabase_config.dart';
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
  test('AG-02 feature gates remain strictly false by default', () {
    expect(SupabaseConfig.e3TransactionsEnabled, isFalse);
    expect(SupabaseConfig.e7OrdersEnabled, isFalse);
    expect(SupabaseConfig.e7AddressesEnabled, isFalse);
    expect(SupabaseConfig.e7PaymentSandboxEnabled, isFalse);
    expect(SupabaseConfig.e8RouteMapEnabled, isFalse);
    expect(SupabaseConfig.e8StoresEnabled, isFalse);
    expect(SupabaseConfig.e8TrackingEnabled, isFalse);
    expect(SupabaseConfig.e8PackingAssistantEnabled, isFalse);
  });

  test(
    'AG-02 contrast comparison: textSecondary fixes selected mint ratio',
    () {
      const selectedMint = Color(0xFFEAF7F2);
      const unselectedBg = Color(0xFFF8FAFC);
      const guideBg = Color(0xFFF8FBFA);
      const holdNoteFg = Color(0xFF8A5A00);

      // AG-02 measured the original muted token against the selected tile.
      final oldSelectedSubtitle = _contrastRatio(
        const Color(0xFF64748B),
        selectedMint,
      );
      final newSelectedSubtitle = _contrastRatio(
        UiPalette.textSecondary,
        selectedMint,
      );
      final unselectedSubtitle = _contrastRatio(
        UiPalette.textMuted,
        unselectedBg,
      );
      final titleOnMint = _contrastRatio(UiPalette.navy, selectedMint);
      final guideBody = _contrastRatio(UiPalette.textSecondary, guideBg);
      final holdNote = _contrastRatio(holdNoteFg, guideBg);

      // Emit measured values into test log for audit evidence.
      // ignore: avoid_print
      print(
        'CONTRAST_LOG: '
        'old_selected_muted=${oldSelectedSubtitle.toStringAsFixed(3)}:1 | '
        'new_selected_secondary=${newSelectedSubtitle.toStringAsFixed(3)}:1 | '
        'unselected_muted=${unselectedSubtitle.toStringAsFixed(3)}:1 | '
        'selected_title=${titleOnMint.toStringAsFixed(3)}:1 | '
        'guide_body=${guideBody.toStringAsFixed(3)}:1 | '
        'hold_note=${holdNote.toStringAsFixed(3)}:1',
      );

      expect(oldSelectedSubtitle, lessThan(4.5));
      expect(
        _contrastRatio(UiPalette.textMuted, selectedMint),
        greaterThanOrEqualTo(4.5),
      );
      expect(newSelectedSubtitle, greaterThanOrEqualTo(4.5));
      expect(unselectedSubtitle, greaterThanOrEqualTo(4.5));
      expect(titleOnMint, greaterThanOrEqualTo(4.5));
      expect(guideBody, greaterThanOrEqualTo(4.5));
      expect(holdNote, greaterThanOrEqualTo(4.5));
    },
  );

  test(
    'AG-02 frozen candidate asset paths exist and match total 81086 bytes',
    () {
      final files = [
        PackingC7CorrectivePreview.cr01Standard256,
        PackingC7CorrectivePreview.cr02Exploded512,
        PackingC7CorrectivePreview.cr03Wrap512,
        PackingC7CorrectivePreview.cr04FillRc2512,
      ];
      var total = 0;
      for (final path in files) {
        final f = File(path);
        expect(f.existsSync(), isTrue, reason: 'Missing $path');
        total += f.lengthSync();
      }
      expect(total, 81086);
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
        'AG-02 measured bounds ${size.width.toInt()}x${size.height.toInt()} @ ${(scale * 100).toInt()}%',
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

          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('c7-tier-art-standard')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          final cr01Art = tester.getSize(
            find.byKey(const ValueKey('c7-tier-art-standard')),
          );
          final cr01Card = tester.getSize(
            find.byKey(const ValueKey('c7-tier-standard')),
          );
          expect(cr01Art, const Size(84, 84));
          expect(cr01Card.height, greaterThanOrEqualTo(48));
          expect(cr01Card.width, greaterThanOrEqualTo(48));

          String cr02Summary = 'hidden@scale>=1.6';
          String step1Summary = 'icon_text@scale>=1.6';
          String step3Summary = 'icon_text@scale>=1.6';

          if (scale < 1.6) {
            await tester.scrollUntilVisible(
              find.byKey(const ValueKey('c7-cr02-bounds')),
              300,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            final cr02 = tester.getSize(
              find.byKey(const ValueKey('c7-cr02-bounds')),
            );
            expect(cr02.width, lessThanOrEqualTo(240.01));
            expect(cr02.height, lessThanOrEqualTo(300.01));
            cr02Summary =
                '${cr02.width.toStringAsFixed(1)}x${cr02.height.toStringAsFixed(1)}';

            await tester.scrollUntilVisible(
              find.byKey(const ValueKey('c7-step-art-1')),
              300,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            final s1 = tester.getSize(
              find.byKey(const ValueKey('c7-step-art-1')),
            );
            final expectedMode = s1.height == 120 ? 'stack' : 'row';
            step1Summary =
                '${s1.width.toStringAsFixed(1)}x${s1.height.toStringAsFixed(1)}($expectedMode)';

            await tester.scrollUntilVisible(
              find.byKey(const ValueKey('c7-step-art-3')),
              300,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            final s3 = tester.getSize(
              find.byKey(const ValueKey('c7-step-art-3')),
            );
            step3Summary =
                '${s3.width.toStringAsFixed(1)}x${s3.height.toStringAsFixed(1)}(${s3.height == 120 ? "stack" : "row"})';
          } else {
            expect(find.byKey(const ValueKey('c7-cr02-bounds')), findsNothing);
            expect(find.byKey(const ValueKey('c7-step-art-1')), findsNothing);
            expect(find.byKey(const ValueKey('c7-step-art-3')), findsNothing);
          }

          // ignore: avoid_print
          print(
            'BOUNDS_LOG: ${size.width.toInt()}x${size.height.toInt()}@${scale.toInt()}x | '
            'CR01_art=${cr01Art.width.toStringAsFixed(0)}x${cr01Art.height.toStringAsFixed(0)} | '
            'CR01_card=${cr01Card.width.toStringAsFixed(1)}x${cr01Card.height.toStringAsFixed(1)} | '
            'CR02=$cr02Summary | CR03=$step1Summary | CR04=$step3Summary',
          );

          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('AG-02 keyboard Tab, selected semantics, and no duplicate labels', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const PackingC7CorrectivePreview(),
      ),
    );
    await tester.pumpAndSettle();

    // Initially Standar is checked; Ekstra & Maksimal are unchecked (radio semantics).
    expect(
      tester.getSemantics(find.byKey(const ValueKey('c7-tier-standard'))).label,
      'Standar. Buffer dasar · CR-01 RC1 256w',
    );
    final stdFlags = tester
        .getSemantics(find.byKey(const ValueKey('c7-tier-standard')))
        .flagsCollection;
    expect(stdFlags.isChecked, CheckedState.isTrue);
    expect(stdFlags.isInMutuallyExclusiveGroup, isTrue);
    expect(
      tester
          .getSemantics(find.byKey(const ValueKey('c7-tier-extra')))
          .flagsCollection
          .isChecked,
      CheckedState.isFalse,
    );

    // Tab forward until Ekstra receives primary focus, then activate via Enter.
    bool isFocusedInside(Key targetKey) {
      final focusCtx = FocusManager.instance.primaryFocus?.context;
      if (focusCtx == null) return false;
      var matched = false;
      focusCtx.visitAncestorElements((ancestor) {
        if (ancestor.widget.key == targetKey) {
          matched = true;
          return false;
        }
        return true;
      });
      return focusCtx.widget.key == targetKey || matched;
    }

    var sawExtraFocus = false;
    for (var i = 0; i < 8; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      if (isFocusedInside(const ValueKey('c7-tier-extra'))) {
        sawExtraFocus = true;
        break;
      }
    }
    expect(sawExtraFocus, isTrue, reason: 'Tab should reach Ekstra card');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(
      tester
          .getSemantics(find.byKey(const ValueKey('c7-tier-extra')))
          .flagsCollection
          .isChecked,
      CheckedState.isTrue,
    );
    // Ekstra & Maksimal share extraProtection buffer (26x21x16 cm).
    expect(find.textContaining('26 × 21 × 16 cm'), findsOneWidget);

    // Tab to Maksimal and activate via Space.
    var sawMaxFocus = false;
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      if (isFocusedInside(const ValueKey('c7-tier-maximum'))) {
        sawMaxFocus = true;
        break;
      }
    }
    expect(sawMaxFocus, isTrue, reason: 'Tab should reach Maksimal card');
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(
      tester
          .getSemantics(find.byKey(const ValueKey('c7-tier-maximum')))
          .flagsCollection
          .isChecked,
      CheckedState.isTrue,
    );
    expect(find.textContaining('26 × 21 × 16 cm'), findsOneWidget);

    // ignore: avoid_print
    print(
      'A11Y_LOG: tab_reached_extra=$sawExtraFocus(Enter) | '
      'tab_reached_max=$sawMaxFocus(Space) | extra_max_shared_buffer=26x21x16',
    );
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets(
    'AG-02 Step 2 reuses packaging category icon and row bounds respect 140x116 / 132x112',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 2200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const PackingC7CorrectivePreview(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getSize(find.byKey(const ValueKey('c7-step-art-1'))),
        const Size(140, 116),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('c7-step-art-2'))),
        const Size(140, 116),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('c7-step-art-3'))),
        const Size(140, 116),
      );
      expect(
        find.textContaining('ic-commerce-packaging-128.webp'),
        findsOneWidget,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const PackingC7CorrectivePreview(rowArtSize: Size(132, 112)),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(const ValueKey('c7-step-art-1'))),
        const Size(132, 112),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AG-02 missing-asset fallback works for CR-01, CR-02, CR-03, CR-04',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 2200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const PackingC7CorrectivePreview(simulateMissingAssets: true),
        ),
      );
      await tester.pumpAndSettle();

      // CR-01 falls back to inventory icon + live text.
      expect(find.byIcon(Icons.inventory_2_outlined), findsWidgets);
      expect(find.text('Standar'), findsOneWidget);
      // CR-02 falls back to text diagram notice + 4 live layer labels.
      expect(find.text('Fallback diagram teks aktif'), findsOneWidget);
      expect(find.text('1. Gelas / barang rapuh (ilustrasi)'), findsOneWidget);
      expect(find.text('4. Kardus luar pelindung'), findsOneWidget);
      // CR-03, Step 2 reuse, & CR-04 fall back to step icons + live instructions.
      expect(find.text('1. Bungkus Barang'), findsOneWidget);
      expect(find.text('2. Siapkan Kardus'), findsOneWidget);
      expect(find.text('3. Isi Ruang Kosong'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
