import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/features/admin/presentation/admin_preview_app.dart';
import 'package:ongkirin/features/admin/presentation/admin_preview_shell.dart';
import 'package:ongkirin/features/admin/presentation/admin_preview_state.dart';
import 'package:ongkirin/features/admin/presentation/admin_stock_adjustment.dart';
import 'package:ongkirin/features/admin/presentation/admin_visibility_confirm.dart';

void main() {
  const viewports = <Size>[
    Size(1440, 900),
    Size(768, 1024),
    Size(430, 932),
    Size(390, 844),
    Size(320, 844),
  ];

  group('AdminPreviewWorkspace responsive matrix', () {
    for (final page in AdminPreviewPage.values) {
      testWidgets(
        '${page.name} renders cleanly at 1440/768/430/390/320dp and 200% text',
        (tester) async {
          for (final size in viewports) {
            await tester.binding.setSurfaceSize(size);
            await tester.pumpWidget(
              MaterialApp(
                theme: AppTheme.light,
                home: MediaQuery(
                  data: MediaQueryData(
                    size: size,
                    textScaler: TextScaler.linear(
                      size.width <= 320 || size.width == 768 ? 2.0 : 1.0,
                    ),
                  ),
                  child: AdminPreviewWorkspace(initialPage: page),
                ),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 350));
            expect(
              tester.takeException(),
              isNull,
              reason: '${page.name} overflowed at $size',
            );
          }
          addTearDown(() => tester.binding.setSurfaceSize(null));
        },
      );
    }
  });

  group('AdminPreviewWorkspace states', () {
    for (final mode in AdminPreviewMode.values) {
      testWidgets('mode ${mode.name} renders on products cleanly', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: AdminPreviewWorkspace(
              initialPage: AdminPreviewPage.products,
              initialMode: mode,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        if (mode == AdminPreviewMode.denied) {
          expect(find.text('Contoh akses ditolak'), findsOneWidget);
          expect(find.text('Kardus S'), findsNothing);
        } else if (mode == AdminPreviewMode.empty) {
          expect(find.text('Belum ada produk'), findsOneWidget);
        } else if (mode == AdminPreviewMode.error) {
          expect(find.text('Katalog admin belum dapat dimuat'), findsOneWidget);
        } else if (mode == AdminPreviewMode.unavailable) {
          expect(find.text('Kontrak katalog belum aktif'), findsOneWidget);
        } else if (mode == AdminPreviewMode.reference) {
          expect(find.text('Kardus S'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('Products search, category filter reset cursor, and pagination', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const AdminPreviewWorkspace(
          initialPage: AdminPreviewPage.products,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Halaman 1/3'), findsOneWidget);
    expect(find.text('Kardus S'), findsOneWidget);

    final nextBtn = find.byTooltip('Halaman berikutnya');
    await tester.ensureVisible(nextBtn);
    await tester.tap(nextBtn);
    await tester.pumpAndSettle();
    expect(find.text('Halaman 2/3'), findsOneWidget);
    expect(find.text('Stretch film'), findsOneWidget);

    final searchField = find.byKey(const ValueKey('admin-product-search'));
    await tester.ensureVisible(searchField);
    await tester.enterText(searchField, 'Printer');
    await tester.pumpAndSettle();

    expect(find.text('Halaman 1/1'), findsOneWidget);
    expect(find.text('Printer Thermal Mini'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Product editor validates draft, confirms discard on Esc, and keeps save disabled',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const AdminPreviewWorkspace(
            initialPage: AdminPreviewPage.products,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tambah produk (preview)'));
      await tester.pumpAndSettle();

      expect(find.text('Tambah produk · preview'), findsOneWidget);
      final saveBtn = find.widgetWithText(
        FilledButton,
        'Simpan · menunggu kontrak',
      );
      expect(tester.widget<FilledButton>(saveBtn).onPressed, isNull);

      final validateBtn = find.byKey(
        const ValueKey('admin-validate-draft-btn'),
      );
      await tester.ensureVisible(validateBtn);
      await tester.tap(validateBtn);
      await tester.pumpAndSettle();
      expect(find.text('Draft perlu diperbaiki'), findsOneWidget);
      expect(find.text('• Nama wajib diisi untuk draft.'), findsOneWidget);
      expect(find.textContaining('Nama wajib diisi'), findsNWidgets(2));

      await tester.ensureVisible(
        find.byKey(const ValueKey('admin-editor-name')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('admin-editor-name')),
        'Kardus Baru',
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Buang perubahan draft?'), findsOneWidget);

      await tester.tap(find.text('Tetap edit'));
      await tester.pumpAndSettle();
      expect(find.text('Tambah produk · preview'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buang draft'));
      await tester.pumpAndSettle();
      expect(find.text('Tambah produk · preview'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Orders detail drawer closes on Escape with PII hidden', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const AdminPreviewWorkspace(initialPage: AdminPreviewPage.orders),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('Preview drawer detail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Detail pesanan'), findsOneWidget);
    expect(find.text('Data penerima disembunyikan'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Detail pesanan'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stock adjustment drawer and visibility dialog keep A3 locked', (
    tester,
  ) async {
    const sample = AdminReferenceProduct(
      sku: 'PKG-001',
      name: 'Kardus S',
      category: 'Kemasan',
      unit: '1 pcs',
      stock: 10,
      reservedStock: 3,
      isActive: true,
    );
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => Row(
              children: [
                ElevatedButton(
                  onPressed: () => showAdminStockAdjustmentDrawer(
                    context: context,
                    product: sample,
                  ),
                  child: const Text('Stock'),
                ),
                ElevatedButton(
                  onPressed: () => showAdminVisibilityConfirmDialog(
                    context: context,
                    product: sample,
                  ),
                  child: const Text('Archive'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Stock'));
    await tester.pumpAndSettle();
    expect(find.text('Reserved stock terlindungi'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('admin-stock-target')),
      '2',
    );
    await tester.ensureVisible(find.text('Periksa batas lokal'));
    await tester.tap(find.text('Periksa batas lokal'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('tidak boleh di bawah reserved_stock'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Ajukan · menunggu A3'),
          )
          .onPressed,
      isNull,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada penghapusan permanen'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Arsipkan · menunggu A3'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Desktop sidebar lists Tentang on top and Profil footer opens account/logout menu',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const AdminPreviewWorkspace(
            initialPage: AdminPreviewPage.dashboard,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Tentang'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);
      expect(find.text('State preview'), findsNothing);

      // Clicking Profil footer opens Ke akun / Keluar popup menu.
      await tester.tap(find.text('Profil'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Ke akun'), findsOneWidget);
      expect(find.text('Keluar'), findsOneWidget);

      await tester.tap(find.text('Ke akun'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Profil admin'), findsOneWidget);

      // Re-open menu and verify Keluar dialog keeps auth disabled.
      await tester.tap(find.text('Profil'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('Keluar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Keluar dari Ongkirin Admin?'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Keluar · menunggu A1'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Batal'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Mobile uses bottom navigation bar with Analitik and Profil/Tentang menu',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const AdminPreviewWorkspace(
            initialPage: AdminPreviewPage.dashboard,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Toko'), findsOneWidget);
      expect(find.text('Analitik'), findsOneWidget);
      expect(find.byTooltip('Menu profil'), findsOneWidget);
      await tester.tap(find.byTooltip('Menu profil'));
      await tester.pumpAndSettle();
      expect(find.text('Tentang'), findsOneWidget);
      expect(find.text('State preview'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
