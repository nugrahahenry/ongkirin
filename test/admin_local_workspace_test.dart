import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ongkirin/core/config/supabase_config.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/repositories/admin_read_repository.dart';
import 'package:ongkirin/features/admin/presentation/admin_local_workspace.dart';

const _operator = '00000000-0000-4000-8000-000000000002';

AdminReadRepository _repository(http.Client client) => AdminReadRepository(
  client: client,
  readSession: () =>
      const SupabaseSession(accessToken: 'fixture', userId: _operator),
  origin: Uri.parse('http://127.0.0.1:56421'),
  publishableKey: 'sb_publishable_fixture',
  enabled: true,
);

Map<String, Object?> _product(String name, String suffix) => {
  'id': '00000000-0000-4000-8000-0000000000$suffix',
  'sku': null,
  'slug': 'fixture-$suffix',
  'name': name,
  'description': '',
  'category_id': null,
  'price': 4500,
  'weight_grams': 100,
  'unit_label': null,
  'stock': 8,
  'reserved_stock': 2,
  'available_qty': 6,
  'image_url': null,
  'is_demo': true,
  'is_active': true,
  'is_bundle': false,
  'integrity_flags': <String>[],
};

void main() {
  if (SupabaseConfig.localPhotos) {
    testWidgets('refreshing a cover preserves the filtered catalog', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 1000);
      addTearDown(tester.view.reset);
      var loads = 0;
      final bundle = _product('Paket', '81')
        ..addAll({'is_bundle': true, 'sku': 'PKG-030'});
      final client = MockClient((req) async {
        final op = jsonDecode(req.body)['operation'];
        if (op == 'ADM-CATALOG-L' && ++loads > 1) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
        final data = switch (op) {
          'ADM-CATALOG-L' => {
            'items': [bundle, _product('Mailer', '82')],
            'next_cursor': null,
          },
          'ADM-PHOTO-COVERS' => {'items': []},
          'ADM-PHOTO-L' => {
            'items': [],
            'product_id': bundle['id'],
            'revision': '1',
            'result': 'ready',
          },
          _ => fail('Unexpected request'),
        };
        return http.Response(
          jsonEncode({
            'schema_version': op == 'ADM-CATALOG-L' ? 2 : 1,
            'operation': op,
            'scope_label': 'demo',
            'as_of': '2026-12-28T15:00:00Z',
            'data_status': 'ready',
            'data': data,
          }),
          200,
        );
      });
      addTearDown(client.close);
      final repo = AdminReadRepository(
        client: client,
        enabled: true,
        origin: Uri.parse('http://127.0.0.1:56821'),
        publishableKey: 'sb_publishable_fixture',
        readSession: () =>
            const SupabaseSession(accessToken: 'fixture', userId: _operator),
      );
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: AdminLocalWorkspace(
            repository: repo,
            capabilities: const {'ADM-CATALOG-L', 'ADM-EDIT'},
            onSignOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Produk').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'PKG-030');
      await tester.pumpAndSettle();
      expect(find.text('Mailer'), findsNothing);
      await tester.tap(find.text('Kelola foto'));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Tambah foto'))).pop(true);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(loads, 2);
      expect(find.text('PKG-030'), findsOneWidget);
      expect(find.text('Mailer'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'local Admin shows server metrics and catalog pages with no editing actions',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 1000);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final operations = <String>[];
      final client = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final operation = body['operation'] as String;
        operations.add(operation);
        final secondPage = body['cursor'] == 'fixture-page-2';
        final data = switch (operation) {
          'ADM-METRICS-P' => {
            'active_products': {'status': 'ready', 'value': 2},
            'low_stock': {'status': 'ready', 'value': 1},
            'low_stock_threshold': 7,
          },
          'ADM-CATALOG-L' => {
            'items': [
              secondPage
                  ? _product('Kardus Fixture', '82')
                  : _product('Mailer Fixture', '81'),
            ],
            'next_cursor': secondPage ? null : 'fixture-page-2',
          },
          'ADM-STORES' => {
            'items': [
              {
                'id': '00000000-0000-4000-8000-000000000071',
                'name': 'Gudang Fixture',
                'district': 'Distrik Fixture',
                'city': 'Kota Fixture',
                'province': 'Provinsi Fixture',
                'address_line': 'Alamat fasilitas sintetis',
                'rajaongkir_location_id': 17,
                'packing_weight_grams': 10,
              },
            ],
          },
          _ => fail('Unexpected Admin operation'),
        };
        return http.Response(
          jsonEncode({
            'schema_version': operation == 'ADM-STORES' ? 1 : 2,
            'operation': operation,
            'scope_label': 'demo',
            'as_of': '2026-12-28T15:00:00Z',
            'data_status': 'ready',
            'data': data,
          }),
          200,
        );
      });
      addTearDown(client.close);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: AdminLocalWorkspace(
            repository: _repository(client),
            capabilities: const {
              'ADM-CAP',
              'ADM-METRICS-P',
              'ADM-CATALOG-L',
              'ADM-STORES',
            },
            onSignOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Akses baca saja'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Stok tersedia ≤ 7 unit.'), findsOneWidget);

      await tester.tap(find.text('Produk').first);
      await tester.pumpAndSettle();
      expect(find.text('Mailer Fixture'), findsOneWidget);
      expect(find.text('Kardus Fixture'), findsOneWidget);
      expect(find.text('8 / 2 / 6'), findsNWidgets(2));
      expect(find.text('1–2 dari 2 produk'), findsOneWidget);
      expect(find.text('Tambah produk (preview)'), findsNothing);
      expect(find.text('Aksi'), findsNothing);

      await tester.tap(find.text('Toko pengiriman').first);
      await tester.pumpAndSettle();
      expect(find.text('Gudang Fixture'), findsOneWidget);
      expect(operations, [
        'ADM-METRICS-P',
        'ADM-CATALOG-L',
        'ADM-CATALOG-L',
        'ADM-STORES',
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'stock conflict reloads before retry and an uncertain write reuses its key',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 1000);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var reads = 0;
      var stock = 8;
      final writes = <Map<String, dynamic>>[];
      final item = _product('Mailer', '81');
      final client = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final op = body['operation'] as String;
        Map<String, dynamic> data;
        switch (op) {
          case 'ADM-METRICS-P':
            data = {
              'active_products': {'status': 'ready', 'value': 1},
              'low_stock': {'status': 'unavailable', 'value': null},
              'low_stock_threshold': null,
            };
          case 'ADM-CATALOG-L':
            data = {
              'items': [
                {...item, 'stock': stock, 'available_qty': stock - 2},
              ],
              'next_cursor': null,
            };
          case 'ADM-STOCK-GET':
            reads++;
            data = {
              'id': item['id'],
              'revision': reads.toString(),
              'stock': stock,
              'reserved_stock': 2,
              'available_qty': stock - 2,
            };
          case 'ADM-STOCK':
            writes.add(body);
            if (writes.length == 1) return http.Response('', 409);
            stock = 12;
            if (writes.length == 2) throw http.ClientException('response lost');
            data = {
              'outcome': 'replayed',
              'correlation_id': _operator,
              'revision': '3',
              'authoritative_row': {
                'id': item['id'],
                'stock': 12,
                'reserved_stock': 2,
                'available_qty': 10,
              },
            };
          default:
            fail('Unexpected operation');
        }
        return http.Response(
          jsonEncode({
            'schema_version': op.startsWith('ADM-STOCK') ? 1 : 2,
            'operation': op,
            'scope_label': 'demo',
            'as_of': '2026-12-28T15:00:00Z',
            'data_status': 'ready',
            'data': data,
          }),
          200,
        );
      });
      addTearDown(client.close);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: AdminLocalWorkspace(
            repository: _repository(client),
            onSignOut: () {},
            capabilities: const {'ADM-STOCK'},
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> press(String label) async {
        await tester.tap(find.text(label).first);
        await tester.pumpAndSettle();
      }

      await press('Produk');
      await press('Atur stok');
      final input = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(input, '1');
      await press('Simpan stok');
      expect(writes, isEmpty);
      await tester.enterText(input, '12');
      await press('Simpan stok');
      await press('Muat ulang');
      expect(reads, 2);
      await tester.enterText(input, '12');
      await press('Simpan stok');
      await press('Coba lagi');
      expect(writes.length, 3);
      expect(
        writes.first['idempotency_key'],
        isNot(writes.last['idempotency_key']),
      );
      expect(writes[1], writes[2]);
      expect(writes.last['expected_revision'], '2');
      expect(find.text('12 / 2 / 10'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'catalog draft, edit, publish and archive honor the live revision',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 1000);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const category = '00000000-0000-4000-8000-000000000086';
      final item = _product('Kotak', '81')
        ..addAll({
          'category_id': category,
          'sku': 'KOT-1',
          'unit_label': 'pcs',
          'is_active': false,
          'stock': 0,
          'reserved_stock': 0,
          'available_qty': 0,
        });
      final writes = <Map<String, dynamic>>[];
      var revision = 0;
      final client = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final op = body['operation'] as String;
        final read = op == 'ADM-METRICS-P' || op == 'ADM-CATALOG-L';
        Map<String, dynamic> data;
        if (op == 'ADM-METRICS-P') {
          data = {
            'active_products': {'status': 'ready', 'value': 0},
            'low_stock': {'status': 'unavailable', 'value': null},
            'low_stock_threshold': null,
          };
        } else if (op == 'ADM-CATALOG-L') {
          data = {
            'items': [if (revision > 0) item],
            'next_cursor': null,
          };
        } else if (op.endsWith('-GET')) {
          data = {
            'categories': [
              {'id': category, 'name': 'Kemasan demo'},
            ],
            'product': op == 'ADM-CREATE-GET'
                ? null
                : {...item, 'revision': revision.toString()},
          };
        } else {
          writes.add(body);
          revision++;
          if (op == 'ADM-EDIT') item['price'] = body['price'];
          if (op == 'ADM-ACTIVE') item['is_active'] = body['is_active'];
          data = {
            'outcome': 'applied',
            'correlation_id': _operator,
            'revision': revision.toString(),
            'authoritative_row': {
              'id': item['id'],
              'is_active': item['is_active'],
            },
          };
        }
        if (!read && !request.url.path.endsWith('/admin-catalog-write-v1')) {
          return http.Response('', 404);
        }
        return http.Response(
          jsonEncode({
            'schema_version': read ? 2 : 1,
            'operation': op,
            'scope_label': 'demo',
            'as_of': '2026-12-28T15:00:00Z',
            'data_status': 'ready',
            'data': data,
          }),
          200,
        );
      });
      addTearDown(client.close);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: AdminLocalWorkspace(
            repository: _repository(client),
            onSignOut: () {},
            capabilities: const {
              'ADM-CATALOG-L',
              'ADM-CREATE',
              'ADM-EDIT',
              'ADM-ACTIVE',
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder.first);
        await tester.tap(finder.first);
        await tester.pumpAndSettle();
      }

      Future<void> input(String field, String value) async {
        final finder = find.byKey(ValueKey('product-$field'));
        await tester.ensureVisible(finder);
        await tester.enterText(finder, value);
      }

      Future<void> select(String label) async {
        await tap(find.byTooltip('Aksi KOT-1'));
        expect(find.text('Atur stok'), findsNothing);
        await tap(find.text(label));
      }

      await tap(find.text('Produk'));
      await tap(find.text('Tambah produk'));
      await input('name', 'Kotak');
      await input('sku', 'KOT-1');
      await input('slug', 'kot-1');
      await tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(DropdownButtonFormField<String>),
        ),
      );
      await tap(find.text('Kemasan demo').last);
      await input('price', '4500');
      await input('weight', '0');
      await input('unit', 'pcs');
      await tap(find.text('Simpan draf'));
      expect(writes, isEmpty);
      await input('weight', '100');
      await tap(find.text('Simpan draf'));
      expect(writes.single['category_id'], category);
      expect(find.text('Kemasan demo'), findsWidgets);
      expect(find.text(category), findsNothing);
      expect(writes.single.keys, isNot(contains('stock')));
      expect(writes.single.keys, isNot(contains('is_active')));
      await select('Edit produk');
      expect(find.byKey(const ValueKey('product-sku')), findsNothing);
      await input('price', '5000');
      await tap(find.text('Simpan perubahan'));
      expect(writes.last, {
        'operation': 'ADM-EDIT',
        'price': 5000,
        'id': item['id'],
        'expected_revision': '1',
        'idempotency_key': isA<String>(),
      });
      await select('Aktifkan');
      await tap(find.text('Aktifkan produk'));
      await select('Arsipkan');
      await tap(find.text('Arsipkan produk'));
      expect(writes.map((x) => x['operation']), [
        'ADM-CREATE',
        'ADM-EDIT',
        'ADM-ACTIVE',
        'ADM-ACTIVE',
      ]);
      expect(writes.skip(2).map((x) => x['reason']), ['publish', 'archive']);
      expect(writes.skip(2).map((x) => x['expected_revision']), ['2', '3']);
      expect(writes.map((x) => x['idempotency_key']).toSet(), hasLength(4));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'mobile archive conflict cannot invert a transition completed elsewhere',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 740);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final item = _product('Kotak', '87');
      var writes = 0;
      final client = MockClient((request) async {
        final op = jsonDecode(request.body)['operation'] as String;
        if (op == 'ADM-ACTIVE') {
          writes++;
          item['is_active'] = false;
          return http.Response(
            jsonEncode({
              'operation': op,
              'code': 'DEPENDENCY_CONFLICT',
              'message': 'raw provider message',
            }),
            409,
          );
        }
        final data = switch (op) {
          'ADM-METRICS-P' => {
            'active_products': {'status': 'ready', 'value': 1},
            'low_stock': {'status': 'unavailable', 'value': null},
            'low_stock_threshold': null,
          },
          'ADM-CATALOG-L' => {
            'items': [item],
            'next_cursor': null,
          },
          'ADM-ACTIVE-GET' => {
            'categories': [],
            'product': {...item, 'revision': (writes + 1).toString()},
          },
          _ => fail('Unexpected operation'),
        };
        return http.Response(
          jsonEncode({
            'schema_version': op == 'ADM-ACTIVE-GET' ? 1 : 2,
            'operation': op,
            'scope_label': 'demo',
            'data_status': 'ready',
            'data': data,
            'as_of': '2026-12-28T15:00:00Z',
          }),
          200,
        );
      });
      addTearDown(client.close);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: AdminLocalWorkspace(
            repository: _repository(client),
            onSignOut: () {},
            capabilities: const {'ADM-CATALOG-L', 'ADM-ACTIVE'},
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> press(String label) async {
        final button = find.text(label).first;
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await press('Produk');
      await press('Arsipkan');
      await press('Arsipkan produk');
      expect(find.textContaining('Arsip ditunda'), findsOneWidget);
      expect(find.textContaining('raw provider'), findsNothing);
      await press('Muat ulang');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Aktifkan'), findsOneWidget);
      expect(writes, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
