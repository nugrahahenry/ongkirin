import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/features/location_search/location_permission_dialog.dart';
import 'package:ongkirin/features/motion/signature_experience_gallery.dart';
import 'package:ongkirin/features/tracking/tracking_empty_history_view.dart';

void main() {
  const widths = <double>[320, 390, 1440];

  group('LocationPermissionSheet', () {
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
              child: Scaffold(
                body: LocationPermissionSheet(onAllow: () {}, onManual: () {}),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Izinkan lokasi'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Izinkan lokasi'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('showLocationPermissionSheet returns true/false accurately', (
      tester,
    ) async {
      bool? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await showLocationPermissionSheet(context);
                },
                child: const Text('Prompt'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Prompt'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Cari secara manual'));
      await tester.tap(find.text('Cari secara manual'));
      await tester.pumpAndSettle();
      expect(result, isFalse);

      await tester.tap(find.text('Prompt'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Izinkan lokasi'));
      await tester.tap(find.text('Izinkan lokasi'));
      await tester.pumpAndSettle();
      expect(result, isTrue);
    });
  });

  group('TrackingEmptyHistoryView', () {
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
              child: Scaffold(
                body: SingleChildScrollView(
                  child: TrackingEmptyHistoryView(
                    actionLabel: 'Kembali',
                    onAction: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Belum ada riwayat pelacakan'), findsOneWidget);
        expect(find.text('Menunggu adapter kurir resmi'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('SignatureExperienceGallery displays State Lokasi & Resi tab', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const SignatureExperienceGallery(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('State Lokasi & Resi'));
    await tester.pumpAndSettle();

    expect(find.text('Izinkan akses lokasi?'), findsOneWidget);
    expect(find.text('Belum ada riwayat pelacakan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
