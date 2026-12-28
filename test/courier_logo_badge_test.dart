import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/features/tools/tools_availability_panel.dart';

void main() {
  test('All 12 bundled courier PNG logos exist under assets/couriers', () {
    for (final path in [
      'assets/couriers/jne.png',
      'assets/couriers/jnt.png',
      'assets/couriers/lion.png',
      'assets/couriers/pos.png',
      'assets/couriers/sapx.png',
      'assets/couriers/sicepat.png',
      'assets/couriers/ide.png',
      'assets/couriers/tiki.png',
      'assets/couriers/spx.png',
      'assets/couriers/wahana.png',
      'assets/couriers/sentral.png',
      'assets/couriers/ninja.png',
    ]) {
      expect(File(path).existsSync(), isTrue, reason: 'Missing $path');
    }
  });

  testWidgets(
    'NeutralCourierBadge uses images for 12 mapped couriers and fallback for REX/unknown',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Wrap(
                children: [
                  NeutralCourierBadge(courierName: 'JNE', courierCode: 'jne'),
                  NeutralCourierBadge(courierName: 'J&T', courierCode: 'jnt'),
                  NeutralCourierBadge(
                    courierName: 'Lion Parcel',
                    courierCode: 'lion',
                  ),
                  NeutralCourierBadge(courierName: 'POS', courierCode: 'pos'),
                  NeutralCourierBadge(courierName: 'SAP', courierCode: 'sap'),
                  NeutralCourierBadge(courierName: 'SAPX', courierCode: 'sapx'),
                  NeutralCourierBadge(
                    courierName: 'SiCepat',
                    courierCode: 'sicepat',
                  ),
                  NeutralCourierBadge(
                    courierName: 'ID Express',
                    courierCode: 'ide',
                  ),
                  NeutralCourierBadge(courierName: 'TIKI', courierCode: 'tiki'),
                  NeutralCourierBadge(courierName: 'SPX', courierCode: 'spx'),
                  NeutralCourierBadge(
                    courierName: 'Wahana',
                    courierCode: 'wahana',
                  ),
                  NeutralCourierBadge(
                    courierName: 'Sentral Cargo',
                    courierCode: 'sentral',
                  ),
                  NeutralCourierBadge(
                    courierName: 'Ninja Xpress',
                    courierCode: 'ninja',
                  ),
                  NeutralCourierBadge(courierName: 'REX', courierCode: 'rex'),
                  NeutralCourierBadge(
                    courierName: 'Unknown',
                    courierCode: 'unknown_xyz',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(Image), findsNWidgets(13));
      expect(find.byIcon(Icons.local_shipping_outlined), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Horizontal courier badge uses 80x40 dp at default size 40', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: Center(
            child: NeutralCourierBadge(courierName: 'POS', courierCode: 'pos'),
          ),
        ),
      ),
    );
    await tester.pump();
    final size = tester.getSize(find.byType(NeutralCourierBadge));
    expect(size.width, 80);
    expect(size.height, 40);
    expect(tester.takeException(), isNull);
  });
}
