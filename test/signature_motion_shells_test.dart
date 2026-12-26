import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/features/motion/signature_experience_gallery.dart';
import 'package:ongkirin/features/motion/signature_experience_shell.dart';
import 'package:ongkirin/features/tools/tools_availability_panel.dart';

void main() {
  const widths = <double>[320, 390, 430, 768, 1440];
  const scales = <double>[1.0, 1.5, 2.0];

  final fixtures = <SignatureExperienceViewModel>[
    const SignatureExperienceViewModel(
      kind: SignatureExperienceKind.welcomeAboard,
      displayName: 'Budi',
      primaryActionLabel: 'Lanjutkan',
      secondaryActionLabel: 'Ke Beranda',
    ),
    const SignatureExperienceViewModel(
      kind: SignatureExperienceKind.seeYouAgain,
      primaryActionLabel: 'Kembali ke Beranda',
      secondaryActionLabel: 'Masuk lagi',
    ),
    const SignatureExperienceViewModel(
      kind: SignatureExperienceKind.transactionConfirmed,
      referenceLabel: 'INV-FIXTURE-001',
      amountLabel: 'Rp 119.500',
      primaryActionLabel: 'Lihat detail pesanan',
      secondaryActionLabel: 'Kembali belanja',
    ),
  ];

  group('SignatureExperienceShell', () {
    for (final vm in fixtures) {
      testWidgets('${vm.kind.name} responds immediately with reduced motion', (
        tester,
      ) async {
        var primaryCalls = 0;
        var secondaryCalls = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(390, 844),
                disableAnimations: true,
              ),
              child: SignatureExperienceShell(
                viewModel: vm,
                showProductionMetadata: true,
                onPrimaryAction: () => primaryCalls++,
                onSecondaryAction: () => secondaryCalls++,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final aspectFinder = find.byWidgetPredicate(
          (w) => w is AspectRatio && w.aspectRatio == 1,
        );
        expect(aspectFinder, findsOneWidget);
        expect(find.text(vm.badgeLabel), findsOneWidget);
        expect(find.text(vm.title), findsOneWidget);
        expect(find.textContaining('reduced motion'), findsOneWidget);
        expect(find.textContaining('aset 3D belum terpasang'), findsOneWidget);

        await tester.ensureVisible(find.text(vm.primaryActionLabel));
        await tester.tap(find.text(vm.primaryActionLabel));
        await tester.ensureVisible(find.text(vm.secondaryActionLabel!));
        await tester.tap(find.text(vm.secondaryActionLabel!));
        expect(primaryCalls, 1);
        expect(secondaryCalls, 1);
        expect(tester.takeException(), isNull);
      });
    }

    for (final width in widths) {
      for (final scale in scales) {
        testWidgets(
          'transactionConfirmed fits ${width.toInt()}dp / ${(scale * 100).toInt()}%',
          (tester) async {
            await tester.binding.setSurfaceSize(Size(width, 900));
            addTearDown(() => tester.binding.setSurfaceSize(null));

            await tester.pumpWidget(
              MaterialApp(
                theme: AppTheme.light,
                home: MediaQuery(
                  data: MediaQueryData(
                    size: Size(width, 900),
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: SignatureExperienceShell(
                    viewModel: fixtures.last,
                    showProductionMetadata: true,
                    onPrimaryAction: () {},
                    onSecondaryAction: () {},
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('INV-FIXTURE-001'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });

  group('Shipping tools availability and neutral courier badge', () {
    testWidgets('all E8 tools report honest gated status by default', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ShippingToolStatusCard.routeMap(),
                ShippingToolStatusCard.tracking(),
                ShippingToolStatusCard.packingAssistant(),
                ShippingToolStatusCard.storeLocator(),
                const NeutralCourierBadge(
                  courierName: 'JNE',
                  courierCode: 'jne',
                ),
                const NeutralCourierBadge(
                  courierName: 'SiCepat',
                  courierCode: 'sicepat',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Belum aktif'), findsNWidgets(4));
      expect(find.textContaining('terpisah dari ETA'), findsOneWidget);
      expect(find.textContaining('berdasarkan ukuran'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.local_shipping_outlined), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'SignatureExperienceGallery switches all tabs and reduced motion cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: const SignatureExperienceGallery(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('SESI AKTIF'), findsOneWidget);

        await tester.tap(find.text('See You Again'));
        await tester.pumpAndSettle();
        expect(find.text('SESI DITUTUP'), findsOneWidget);

        await tester.tap(find.text('Transaction Confirmed'));
        await tester.pumpAndSettle();
        expect(find.text('TERVERIFIKASI'), findsOneWidget);
        expect(find.text('INV-FIXTURE-001'), findsOneWidget);

        await tester.tap(find.text('Reduced motion'));
        await tester.pumpAndSettle();
        expect(find.textContaining('reduced motion'), findsOneWidget);

        await tester.tap(find.text('Panel Fitur E8'));
        await tester.pumpAndSettle();
        expect(find.text('Peta Rute'), findsOneWidget);
        expect(find.text('Lacak Resi'), findsOneWidget);
        await tester.drag(find.byType(ListView), const Offset(0, -500));
        await tester.pumpAndSettle();
        expect(find.text('Asisten Packing'), findsOneWidget);
        expect(find.text('Lokasi Toko'), findsOneWidget);
        expect(find.text('Belum aktif'), findsAtLeastNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
