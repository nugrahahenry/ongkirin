import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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
            'low_stock': {'status': 'unavailable', 'value': null},
            'low_stock_threshold': null,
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
            onSignOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Supabase lokal · Baca saja'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);

      await tester.tap(find.text('Produk').first);
      await tester.pumpAndSettle();
      expect(find.text('Mailer Fixture'), findsOneWidget);
      expect(find.text('Kardus Fixture'), findsOneWidget);
      expect(find.text('8 / 2 / 6'), findsNWidgets(2));
      expect(find.text('1–2 dari 2 produk demo'), findsOneWidget);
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
}
