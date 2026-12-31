import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/features/admin/presentation/admin_dashboard_view.dart';
import 'package:ongkirin/features/admin/presentation/admin_preview_state.dart';

void main() {
  for (final width in [320.0, 390.0, 768.0, 1440.0]) {
    testWidgets(
      'Operational dashboard distinguishes unavailable and zero, $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var reviews = 0;
        var visits = 0;
        var actions = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 844),
                disableAnimations: true,
                textScaler: TextScaler.linear(width == 320 ? 2 : 1),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: AdminDashboardView(
                    localReview: true,
                    activeProductsState: const AdminReadState.ready(13),
                    lowStockState: const AdminReadState.ready(0),
                    lowStockThreshold: 5,
                    pendingPaymentState: const AdminReadState.ready(2),
                    reviewFlagState: const AdminReadState.unavailable(),
                    sellerCount: '25+',
                    onNavigate: (_) => actions++,
                    onSellerReview: () => reviews++,
                    onShop: () => visits++,
                    onRefreshPreview: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Pending'), findsNothing);
        expect(find.text('Tidak ada antrean'), findsOneWidget);
        expect(find.text('Jumlah belum tersedia'), findsOneWidget);
        expect(find.text('25+ menunggu tindak lanjut'), findsOneWidget);
        expect(find.text('Data belum tersedia'), findsOneWidget);
        expect(find.text('0'), findsOneWidget);
        double top(String label) => tester.getTopLeft(find.text(label)).dy;
        expect(top('Pantau pembayaran'), lessThan(top('Periksa pengiriman')));
        expect(top('Periksa pengiriman'), lessThan(top('Periksa stok')));
        if (width == 390) {
          expect(top('Produk aktif'), top('Stok menipis'));
          expect(top('Antrean kerja'), lessThan(844));
        }
        for (final label in [
          'Lihat toko',
          'Verifikasi seller',
          'Periksa stok',
        ]) {
          final target = find.text(label);
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
        }
        expect([visits, reviews, actions], [1, 1, 1]);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
