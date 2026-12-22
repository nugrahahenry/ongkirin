import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/features/info/about_ongkirin_screen.dart';
import 'package:ongkirin/features/info/info_help_screen.dart';

void main() {
  const widths = <double>[320, 390, 1440];

  group('InfoHelpScreen', () {
    for (final width in widths) {
      testWidgets('renders cleanly at ${width.toInt()}dp / 200%', (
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
              child: const InfoHelpScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Info & Bantuan'), findsAtLeastNWidgets(1));
        await tester.scrollUntilVisible(
          find.text('Pertanyaan Umum (FAQ)'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Pertanyaan Umum (FAQ)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('opens guide bottom sheet and expands FAQ item', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const InfoHelpScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Panduan\nCek Ongkir'));
      await tester.pumpAndSettle();
      expect(find.text('Panduan Cek Ongkir'), findsOneWidget);
      expect(find.text('Mengerti'), findsOneWidget);

      await tester.tap(find.text('Mengerti'));
      await tester.pumpAndSettle();

      const faqTitle = 'Bagaimana cara cek ongkir di Ongkirin?';
      await tester.ensureVisible(find.text(faqTitle));
      await tester.tap(find.text(faqTitle));
      await tester.pumpAndSettle();
      expect(find.textContaining('Hitung Ongkos Kirim'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('AboutOngkirinScreen', () {
    for (final width in widths) {
      testWidgets('renders cleanly at ${width.toInt()}dp / 200%', (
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
              child: const AboutOngkirinScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tentang Ongkirin'), findsOneWidget);
        expect(find.text('Kemas. Kirim. Tenang.'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Rin'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Rin'), findsOneWidget);
        expect(find.text('Kardus Rin'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('shows license button cleanly', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const AboutOngkirinScreen()),
      );
      await tester.pumpAndSettle();

      final btn = find.text('Lihat lisensi Flutter');
      await tester.scrollUntilVisible(
        btn,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(btn, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
