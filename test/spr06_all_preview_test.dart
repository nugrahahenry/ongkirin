import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/config/supabase_config.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/features/hero_preview/spr06_all_preview_screen.dart';

void main() {
  test('All 12 newly staged WebPs match manifest sizes; B05 NOT staged', () {
    final checks = <String, int>{
      'assets/hero_studio_preview/bg-hero-orders-landscape-768.webp': 20572,
      'assets/hero_studio_preview/bg-hero-orders-landscape-1536.webp': 56376,
      'assets/hero_studio_preview/bg-hero-help-about-landscape-768.webp': 30542,
      'assets/hero_studio_preview/bg-hero-help-about-landscape-1536.webp':
          87600,
      'assets/hero_studio_preview/bg-admin-dashboard-landscape-768.webp': 45762,
      'assets/hero_studio_preview/bg-admin-dashboard-landscape-1536.webp':
          98404,
      'assets/hero_studio_preview/bg-admin-products-landscape-768.webp': 24202,
      'assets/hero_studio_preview/bg-admin-products-landscape-1536.webp': 66600,
      'assets/hero_studio_preview/bg-admin-orders-landscape-768.webp': 36204,
      'assets/hero_studio_preview/bg-admin-orders-landscape-1536.webp': 84242,
      'assets/hero_studio_preview/bg-admin-stores-landscape-768.webp': 33132,
      'assets/hero_studio_preview/bg-admin-stores-landscape-1536.webp': 83060,
    };
    for (final entry in checks.entries) {
      final f = File(entry.key);
      expect(f.existsSync(), isTrue, reason: 'Missing ${entry.key}');
      expect(f.lengthSync(), entry.value, reason: 'Size mismatch ${entry.key}');
    }
    // B05 Analytics must stay unstaged and capability gated.
    expect(
      File(
        'assets/hero_studio_preview/bg-admin-analytics-landscape-768.webp',
      ).existsSync(),
      isFalse,
    );
    expect(
      File(
        'assets/hero_studio_preview/bg-admin-analytics-landscape-1536.webp',
      ).existsSync(),
      isFalse,
    );
    // Feature gates stay default false.
    expect(SupabaseConfig.e3TransactionsEnabled, isFalse);
    expect(SupabaseConfig.e7OrdersEnabled, isFalse);
    expect(SupabaseConfig.e8StoresEnabled, isFalse);
    expect(SupabaseConfig.e8TrackingEnabled, isFalse);
    expect(SupabaseConfig.e8PackingAssistantEnabled, isFalse);
  });

  group('SPR-06 responsive matrix (320/390/430/768/1440 dp x 100%/200%)', () {
    const widths = <double>[320, 390, 430, 768, 1440];
    const scales = <double>[1.0, 2.0];

    for (final tab in [0, 1]) {
      final tabName = tab == 0 ? 'Consumer' : 'Admin';
      for (final w in widths) {
        for (final scale in scales) {
          testWidgets(
            '$tabName renders cleanly at ${w.toInt()}dp / ${(scale * 100).toInt()}%',
            (tester) async {
              await tester.binding.setSurfaceSize(Size(w, 900));
              addTearDown(() => tester.binding.setSurfaceSize(null));

              await tester.pumpWidget(
                MaterialApp(
                  theme: AppTheme.light,
                  home: MediaQuery(
                    data: MediaQueryData(
                      size: Size(w, 900),
                      textScaler: TextScaler.linear(scale),
                      devicePixelRatio: w <= 430 ? 2.0 : 1.0,
                    ),
                    child: Spr06AllPreviewScreen(initialTab: tab),
                  ),
                ),
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);

              final firstKey = tab == 0
                  ? const ValueKey('preview-a02-orders')
                  : const ValueKey('preview-b01-dashboard');
              final lastKey = tab == 0
                  ? const ValueKey('notice-a04-notifications')
                  : const ValueKey('notice-b05-analytics');

              await tester.scrollUntilVisible(
                find.byKey(firstKey),
                260,
                scrollable: find.byType(Scrollable).first,
              );
              expect(tester.takeException(), isNull);

              await tester.scrollUntilVisible(
                find.byKey(lastKey),
                320,
                scrollable: find.byType(Scrollable).first,
              );
              expect(tester.takeException(), isNull);

              // Global theme stays light even on Admin tab with dark B01 hero.
              final ctx = tester.element(find.byType(Spr06AllPreviewScreen));
              expect(Theme.of(ctx).brightness, Brightness.light);
            },
          );
        }
      }
    }
  });

  testWidgets('Admin missing-asset fallback keeps copy & CTA readable', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Spr06AllPreviewScreen(
          initialTab: 1,
          initialMissingFallback: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('studio-bg-fallback')), findsWidgets);
    expect(find.text('Ringkasan Operasional'), findsOneWidget);
    expect(find.text('Kelola produk'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
