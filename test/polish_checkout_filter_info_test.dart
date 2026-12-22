import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/data/models/catalog_category.dart';
import 'package:ongkirin/data/models/catalog_query.dart';
import 'package:ongkirin/data/services/supabase_rest_service.dart';
import 'package:ongkirin/features/catalog/catalog_filter_sheet.dart';
import 'package:ongkirin/features/checkout/checkout_v2_controller.dart';
import 'package:ongkirin/features/favorites/favorites_screen.dart';
import 'package:ongkirin/features/info/notifications_screen.dart';

void main() {
  group('friendlyCheckoutError', () {
    test('maps status codes and provider quota messages accurately', () {
      expect(
        friendlyCheckoutError(
          const SupabaseRestException('Daily limit exceeded', statusCode: 429),
          fallback: 'fallback',
        ),
        contains('Kuota harian'),
      );
      expect(
        friendlyCheckoutError(
          const SupabaseRestException('Invalid JWT', statusCode: 401),
          fallback: 'fallback',
        ),
        contains('Sesi login'),
      );
      expect(
        friendlyCheckoutError(
          const SupabaseRestException('Cart berubah', statusCode: 409),
          fallback: 'fallback',
        ),
        contains('keranjang berubah'),
      );
      expect(
        friendlyCheckoutError(
          const SupabaseRestException(
            'Alamat belum memiliki region RajaOngkir yang terverifikasi.',
            statusCode: 422,
          ),
          fallback: 'fallback',
        ),
        'Alamat belum memiliki region RajaOngkir yang terverifikasi.',
      );
      expect(
        friendlyCheckoutError(
          const SupabaseRestException('Quote unavailable', statusCode: 502),
          fallback: 'fallback',
        ),
        contains('sedang sibuk'),
      );
      expect(
        friendlyCheckoutError(Exception('boom'), fallback: 'fallback'),
        'fallback',
      );
    });
  });

  group('CatalogFilterSheet', () {
    const categories = <CatalogCategory>[
      CatalogCategory(
        id: '1',
        name: 'Kemasan',
        slug: 'kemasan',
        sortOrder: 1,
        isActive: true,
      ),
      CatalogCategory(
        id: '2',
        name: 'Pelindung',
        slug: 'pelindung',
        sortOrder: 2,
        isActive: true,
      ),
    ];

    testWidgets('selects preset, category, sort and returns updated query', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      CatalogQuery? applied;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    applied = await showModalBottomSheet<CatalogQuery>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => const CatalogFilterSheet(
                        initialQuery: CatalogQuery(),
                        categories: categories,
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kemasan'));
      await tester.tap(find.text('< Rp20rb'));
      final sortOption = find.text('Harga terendah');
      await tester.ensureVisible(sortOption);
      await tester.pumpAndSettle();
      await tester.tap(sortOption);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Terapkan'));
      await tester.pumpAndSettle();

      expect(applied, isNotNull);
      expect(applied!.categorySlugs, {'kemasan'});
      expect(applied!.maxPrice, 20000);
      expect(applied!.sort, CatalogSort.priceAscending);
      expect(tester.takeException(), isNull);
    });

    for (final width in <double>[320, 390, 1440]) {
      testWidgets('no overflow at ${width.toInt()}dp / 200%', (tester) async {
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
              child: const Scaffold(
                body: CatalogFilterSheet(
                  initialQuery: CatalogQuery(),
                  categories: categories,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Filter & Urutkan'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('NotificationsScreen & FavoritesScreen', () {
    for (final width in <double>[320, 390, 1440]) {
      testWidgets(
        'Notifications renders cleanly at ${width.toInt()}dp / 200%',
        (tester) async {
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
                child: const NotificationsScreen(),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Notifikasi'), findsAtLeastNWidgets(1));
          await tester.scrollUntilVisible(
            find.text('Backend belum aktif'),
            250,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('Backend belum aktif'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('Favorites renders cleanly at ${width.toInt()}dp / 200%', (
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
              child: const FavoritesScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Favorit Saya'), findsAtLeastNWidgets(1));
        await tester.scrollUntilVisible(
          find.text('Menunggu verifikasi RLS'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Menunggu verifikasi RLS'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
