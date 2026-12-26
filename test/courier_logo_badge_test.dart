import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/features/tools/tools_availability_panel.dart';

void main() {
  test('All 5 bundled courier PNG logos exist under assets/couriers', () {
    for (final path in [
      'assets/couriers/jne.png',
      'assets/couriers/jnt.png',
      'assets/couriers/lion.png',
      'assets/couriers/pos.png',
      'assets/couriers/sapx.png',
    ]) {
      expect(File(path).existsSync(), isTrue, reason: 'Missing $path');
    }
  });

  testWidgets(
    'NeutralCourierBadge uses images for mapped couriers and fallback for others',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: Wrap(
              children: [
                NeutralCourierBadge(courierName: 'JNE', courierCode: 'jne'),
                NeutralCourierBadge(courierName: 'J&T', courierCode: 'jnt'),
                NeutralCourierBadge(
                  courierName: 'Lion Parcel',
                  courierCode: 'lion',
                ),
                NeutralCourierBadge(courierName: 'POS', courierCode: 'pos'),
                NeutralCourierBadge(courierName: 'SAPX', courierCode: 'sapx'),
                NeutralCourierBadge(
                  courierName: 'SiCepat',
                  courierCode: 'sicepat',
                ),
                NeutralCourierBadge(courierName: 'REX', courierCode: 'rex'),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(Image), findsNWidgets(5));
      expect(find.byIcon(Icons.local_shipping_outlined), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );
}
