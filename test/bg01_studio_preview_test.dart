import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/config/supabase_config.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/core/widgets/studio_hero_banner.dart';
import 'package:ongkirin/features/hero_preview/bg01_studio_preview_screen.dart';

void main() {
  test('All 4 staged A01/A03 WebPs match manifest byte counts and exist', () {
    final checks = <String, int>{
      'assets/hero_bg01_preview/bg-hero-calculator-landscape-768.webp': 14688,
      'assets/hero_bg01_preview/bg-hero-calculator-landscape-1536.webp': 38730,
      'assets/hero_bg01_preview/bg-hero-account-auth-landscape-768.webp': 26754,
      'assets/hero_bg01_preview/bg-hero-account-auth-landscape-1536.webp':
          71806,
      'assets/hero/rin-calculator-branded-512.webp': 69048,
      'assets/hero/rin-auth-branded-512.webp': 59916,
      'assets/hero/rin-account-branded-512.webp': 51012,
    };
    for (final entry in checks.entries) {
      final f = File(entry.key);
      expect(f.existsSync(), isTrue, reason: 'Missing ${entry.key}');
      expect(f.lengthSync(), entry.value, reason: 'Size mismatch ${entry.key}');
    }
  });

  test('Mapping register preserves B01 exception, A04 hold, and B05 gate', () {
    expect(kSignatureStudioMappings.length, 10);
    final b01 = kSignatureStudioMappings.firstWhere((m) => m.id == 'B01');
    expect(b01.largeBytes, 98404);
    expect(b01.isDarkHero, isTrue);
    expect(b01.gate, StudioBgGate.mappedNotImplemented);

    final notif = kSignatureStudioMappings.firstWhere(
      (m) => m.scene == 'notifications',
    );
    expect(notif.gate, StudioBgGate.pendingSeparateApproval);

    final b05 = kSignatureStudioMappings.firstWhere((m) => m.id == 'B05');
    expect(b05.gate, StudioBgGate.capabilityGatedNoRuntime);

    // Feature gates stay default false
    expect(SupabaseConfig.e3TransactionsEnabled, isFalse);
    expect(SupabaseConfig.e7OrdersEnabled, isFalse);
    expect(SupabaseConfig.e7AddressesEnabled, isFalse);
    expect(SupabaseConfig.e7PaymentSandboxEnabled, isFalse);
    expect(SupabaseConfig.e8RouteMapEnabled, isFalse);
    expect(SupabaseConfig.e8StoresEnabled, isFalse);
    expect(SupabaseConfig.e8TrackingEnabled, isFalse);
    expect(SupabaseConfig.e8PackingAssistantEnabled, isFalse);
  });

  test('selectBackgroundVariant picks 768w vs 1536w by physical width', () {
    expect(
      StudioHeroBanner.selectBackgroundVariant(
        logicalWidth: 390,
        devicePixelRatio: 1,
        smallAsset: '768.webp',
        largeAsset: '1536.webp',
      ),
      '768.webp',
    );
    expect(
      StudioHeroBanner.selectBackgroundVariant(
        logicalWidth: 390,
        devicePixelRatio: 2,
        smallAsset: '768.webp',
        largeAsset: '1536.webp',
      ),
      '1536.webp',
    );
    expect(
      StudioHeroBanner.selectBackgroundVariant(
        logicalWidth: 1440,
        devicePixelRatio: 1,
        smallAsset: '768.webp',
        largeAsset: '1536.webp',
      ),
      '1536.webp',
    );
  });

  group('BG-01 responsive matrix (320/390/430/768/1440 dp x 100%/200%)', () {
    const widths = <double>[320, 390, 430, 768, 1440];
    const scales = <double>[1.0, 2.0];

    for (final w in widths) {
      for (final scale in scales) {
        testWidgets(
          'renders cleanly at ${w.toInt()}dp / ${(scale * 100).toInt()}%',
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
                  child: const Bg01StudioPreviewScreen(),
                ),
              ),
            );
            await tester.pumpAndSettle();

            await tester.scrollUntilVisible(
              find.byKey(const ValueKey('preview-a01-calculator')),
              200,
              scrollable: find.byType(Scrollable).first,
            );
            expect(find.text('Cek Ongkir'), findsWidgets);
            expect(tester.takeException(), isNull);

            // At <=320dp or 200% text scaling, scrim/decorative layers must hide.
            if (w <= 320 || scale >= 1.6) {
              expect(
                find.byKey(const ValueKey('studio-hero-scrim')),
                findsNothing,
              );
            } else {
              expect(
                find.byKey(const ValueKey('studio-hero-scrim')),
                findsWidgets,
              );
            }

            await tester.scrollUntilVisible(
              find.byKey(const ValueKey('preview-a03-login')),
              250,
              scrollable: find.byType(Scrollable).first,
            );
            expect(find.text('Masuk ke Ongkirin'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });

  testWidgets('Missing-asset fallback preserves live text & CTA cleanly', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1024, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Bg01StudioPreviewScreen(initialMissingFallback: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('studio-bg-fallback')), findsWidgets);
    expect(find.byKey(const ValueKey('studio-fg-fallback')), findsWidgets);
    expect(find.text('Cek Ongkir'), findsWidgets);
    expect(find.text('Pilih kota tujuan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
