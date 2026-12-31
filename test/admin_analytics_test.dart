import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/repositories/admin_read_repository.dart';
import 'package:ongkirin/features/admin/presentation/admin_analytics_view.dart';
import 'package:ongkirin/features/admin/presentation/admin_preview_state.dart';

AdminReadRepository _repository({
  Map<String, Object?> overrides = const {},
  int status = 200,
}) => AdminReadRepository(
  readSession: () => const SupabaseSession(
    accessToken: 'fixture',
    userId: '00000000-0000-4000-8000-000000000002',
  ),
  origin: Uri.parse('http://127.0.0.1:56821'),
  publishableKey: 'sb_publishable_fixture',
  enabled: true,
  client: MockClient((request) async {
    expect(request.url.path, '/functions/v1/admin-analytics-v1');
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    expect(body.keys, unorderedEquals(['operation', 'window_days']));
    return http.Response(
      jsonEncode({
        'schema_version': 1,
        'as_of': '2026-12-31T00:03:00Z',
        'scope_label': 'isolated_demo',
        'operation': body['operation'],
        'data_status': 'ready',
        'data': {
          'window_days': body['window_days'],
          'through_day': '2026-12-31',
          if (body['operation'] == 'ADM-ANALYTICS-SYSTEM') ...{
            'critical_skus': 2,
            'threshold': 4,
            'reserved_skus': 2,
            'fulfillment_review': 1,
            'paid': 2,
            'expired': 1,
            'admin_samples': 3,
            'admin_p95_ms': 57,
            'shipping_samples': 0,
            'shipping_p95_ms': null,
            'shipping_timeouts': 0,
          } else ...{
            'checkouts': 5,
            'converted': 2,
            'paid_orders': 2,
            'sales_idr': 8000,
            'funnel': [60, 40, 20, 10],
            'collections': [10, 11, 12, 13],
            'retention': [60, 20],
            'corridors': [
              ['3171', '3273', 'jne', 12],
            ],
          },
          ...overrides,
        },
      }),
      status,
    );
  }),
);

void main() {
  const scenario = {
    'funnel': [60, 41, 25, 12],
    'collections': [38, 17, 25, 12],
  };

  test('malformed exercise cannot bypass aggregation thresholds', () async {
    for (final delta in [
      {
        'funnel': [60, 41, 25, 7],
      },
      {
        'funnel': [60, 41, 25, 21],
      },
      {'collections': null},
      {
        'collections': [38, 17, 25, 9],
      },
    ]) {
      await expectLater(
        _repository(
          overrides: {
            'scenario': {...scenario, ...delta},
          },
        ).fetchMarketingAnalytics(7),
        throwsA(AdminReadFailure.invalidResponse),
      );
    }
  });

  for (final width in [320.0, 390.0, 1440.0]) {
    testWidgets(
      'scenario is labelled and never added to store totals at $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 844);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final sales = (await _repository(
          overrides: {
            'funnel': null,
            'collections': null,
            'scenario': scenario,
          },
        ).fetchMarketingAnalytics(7)).data;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(
                  textScaler: TextScaler.linear(width == 320 ? 2 : 1),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: AdminAnalyticsView(
                    phase: AdminReadPhase.ready,
                    marketing: sales,
                    canReadMarketing: true,
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.textContaining('60 kunjungan sintetis'), findsOneWidget);
        expect(find.text('12 · 20%'), findsOneWidget);
        expect(find.text('2 dari 5 pesanan lunas'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Bundling Pilihan')).dy,
          lessThan(tester.getTopLeft(find.text('Koleksi Hadiah')).dy),
        );
        await tester.ensureVisible(find.text('Data toko'));
        await tester.tap(find.text('Data toko'));
        await tester.pumpAndSettle();
        expect(find.text('12 · 20%'), findsNothing);
        expect(find.text('Seller Essentials'), findsNothing);
        expect(find.text('2 dari 5 pesanan lunas'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('reports crossing UTC midnight require a fresh pair', (
    tester,
  ) async {
    final health = (await _repository().fetchSystemAnalytics(7)).data;
    final sales = (await _repository(
      overrides: {'through_day': '2027-01-01'},
    ).fetchMarketingAnalytics(7)).data;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminAnalyticsView(
            phase: AdminReadPhase.ready,
            system: health,
            marketing: sales,
            canReadSystem: true,
            canReadMarketing: true,
            onRetryPreview: () {},
          ),
        ),
      ),
    );
    expect(find.textContaining('Periode laporan berubah'), findsOneWidget);
    expect(find.text('Penjualan produk'), findsNothing);
  });

  test(
    'rejects invalid windows, partial small groups and invalid counters',
    () async {
      await expectLater(
        _repository().fetchSystemAnalytics(8),
        throwsA(AdminReadFailure.invalidRequest),
      );
      for (final invalid in [
        {'through_day': '2026-02-31'},
        {'window_days': 30},
        {'converted': 6},
        {
          'funnel': [60, 40, 19, 10],
        },
        {
          'collections': [9, 12, 13, 14],
        },
        {
          'corridors': [
            ['3171', '3273', 'jne', 9],
          ],
        },
      ]) {
        await expectLater(
          _repository(overrides: invalid).fetchMarketingAnalytics(7),
          throwsA(AdminReadFailure.invalidResponse),
        );
      }
      await expectLater(
        _repository(
          overrides: {'shipping_timeouts': 1},
        ).fetchSystemAnalytics(7),
        throwsA(AdminReadFailure.invalidResponse),
      );
      await expectLater(
        _repository(status: 401).fetchSystemAnalytics(7),
        throwsA(AdminReadFailure.authRequired),
      );
      await expectLater(
        _repository(status: 403).fetchMarketingAnalytics(30),
        throwsA(AdminReadFailure.forbidden),
      );
    },
  );

  for (final width in [320.0, 390.0, 1440.0]) {
    testWidgets('analytics renders at width $width and switches period', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = _repository();
      final health = (await repo.fetchSystemAnalytics(7)).data;
      final sales = (await repo.fetchMarketingAnalytics(7)).data;
      int? next;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(
                textScaler: TextScaler.linear(width == 320 ? 2 : 1),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: AdminAnalyticsView(
                  phase: AdminReadPhase.ready,
                  system: health,
                  marketing: sales,
                  canReadSystem: true,
                  canReadMarketing: true,
                  onDaysChanged: (n) => next = n,
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('40%'), findsOneWidget);
      expect(find.text('66,7%'), findsOneWidget);
      expect(find.text('57 ms'), findsOneWidget);
      expect(find.text('3171 → 3273 · JNE'), findsOneWidget);
      expect(find.text('Seller Essentials'), findsOneWidget);
      expect(find.text('Performa koleksi'), findsOneWidget);
      expect(find.text('Skenario'), findsNothing);
      expect(
        find.text('Belum ada sampel Cek Ongkir untuk periode ini.'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          RegExp('lokal|demo|pengujian', caseSensitive: false),
        ),
        findsNothing,
      );
      await tester.ensureVisible(find.text('30 hari'));
      await tester.tap(find.text('30 hari'));
      expect(next, 30);
    });
  }

  testWidgets(
    'empty denominators stay unavailable and restricted sections stay hidden',
    (tester) async {
      final health = (await _repository(
        overrides: {
          'paid': 0,
          'expired': 0,
          'shipping_samples': 4,
          'shipping_p95_ms': 0,
        },
      ).fetchSystemAnalytics(7)).data;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AdminAnalyticsView(
                phase: AdminReadPhase.ready,
                system: health,
                canReadSystem: true,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Belum ada hasil akhir'), findsOneWidget);
      expect(find.text('0 ms'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('Penjualan produk'), findsNothing);
      expect(find.text('Data penjualan belum tersedia'), findsNothing);
    },
  );
}
