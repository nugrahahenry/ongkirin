import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/repositories/admin_read_repository.dart';

const _operatorId = '00000000-0000-4000-8000-000000000002';
const _productId = '00000000-0000-4000-8000-000000000101';
const _categoryId = '00000000-0000-4000-8000-000000000201';
const _session = SupabaseSession(
  accessToken: 'operator-fixture',
  userId: _operatorId,
);
const _key = 'sb_publishable_fixture';

AdminReadRepository _repository(
  http.Client client, {
  bool enabled = true,
  Uri? origin,
  String key = _key,
  SupabaseSession? Function()? readSession,
}) => AdminReadRepository(
  client: client,
  readSession: readSession ?? () => _session,
  origin: origin ?? Uri.parse('http://127.0.0.1:54321'),
  publishableKey: key,
  enabled: enabled,
);

http.Response _ready(
  String operation,
  Map<String, Object?> data, {
  int version = 1,
  String scope = 'own',
}) => http.Response(
  jsonEncode({
    'schema_version': version,
    'operation': operation,
    'scope_label': scope,
    'as_of': '2026-12-28T15:00:00.000Z',
    'data_status': 'ready',
    'data': data,
  }),
  200,
);

Map<String, Object?> _product({
  int stock = 8,
  int reserved = 3,
  int? available = 5,
  bool demo = true,
}) => {
  'id': _productId,
  'sku': null,
  'slug': 'fixture-sku',
  'name': 'Kemasan fixture',
  'description': '',
  'category_id': _categoryId,
  'price': null,
  'weight_grams': null,
  'unit_label': null,
  'image_url': null,
  'stock': stock,
  'reserved_stock': reserved,
  'available_qty': available,
  'is_active': true,
  'is_bundle': false,
  'is_demo': demo,
  'integrity_flags': [if (reserved > stock) 'STOCK_INVALID'],
};

String _fixtureJwt(String role) =>
    'fixture.${base64Url.encode(utf8.encode(jsonEncode({'role': role})))}.fixture';

void main() {
  test(
    'gate off, non-loopback origin, and server credentials never send data',
    () async {
      final client = MockClient((_) async {
        fail('Blocked target sent a request');
      });
      final configs = [
        AdminReadRepository(
          client: client,
          readSession: () => _session,
          origin: Uri.parse('http://127.0.0.1:54321'),
          publishableKey: _key,
        ),
        _repository(client, origin: Uri.parse('https://example.invalid')),
        _repository(client, origin: Uri.parse('http://127.0.0.1:54321/admin')),
        _repository(
          client,
          key:
              'sb_secret_'
              'unusable_fixture',
        ),
        _repository(client, key: _fixtureJwt('service_role')),
      ];
      for (final repository in configs) {
        await expectLater(
          repository.fetchCapabilities(),
          throwsA(AdminReadFailure.unavailable),
        );
      }
    },
  );

  test(
    'a legacy anon key works locally and an absent session makes no request',
    () async {
      final anon = _fixtureJwt('anon');
      final repository = _repository(
        MockClient((request) async {
          expect(request.headers['apikey'], anon);
          return _ready('ADM-STORES', {'items': []}, scope: 'demo');
        }),
        key: anon,
      );
      expect((await repository.fetchStores()).data, isEmpty);

      final signedOut = _repository(
        MockClient((_) async {
          fail('Signed-out request was sent');
        }),
        readSession: () => null,
      );
      await expectLater(
        signedOut.fetchCatalog(),
        throwsA(AdminReadFailure.authRequired),
      );
    },
  );

  test(
    'A1 sends only operation and bearer, keeps profile own, and maps demo store rows',
    () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/functions/v1/admin-read-v1');
        expect(request.followRedirects, isFalse);
        expect(request.headers['authorization'], 'Bearer operator-fixture');
        expect(request.headers['apikey'], _key);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body.keys, ['operation']);
        return switch (body['operation']) {
          'ADM-CAP' => _ready('ADM-CAP', {
            'role': 'admin',
            'capabilities': ['ADM-CAP', 'ADM-STORES', 'ADM-PROFILE'],
          }),
          'ADM-PROFILE' => _ready('ADM-PROFILE', {
            'id': _operatorId,
            'full_name': null,
            'role': 'admin',
          }),
          'ADM-STORES' => _ready('ADM-STORES', {
            'items': [
              {
                'id': _productId,
                'name': 'Toko fixture',
                'district': 'Kecamatan fixture',
                'city': 'Kota fixture',
                'province': 'Provinsi fixture',
                'address_line': 'Alamat fasilitas fixture',
                'rajaongkir_location_id': 1,
                'packing_weight_grams': 0,
              },
            ],
          }, scope: 'demo'),
          _ => fail('Unexpected operation'),
        };
      });
      final repository = _repository(client);
      expect((await repository.fetchCapabilities()).data, {
        'ADM-CAP',
        'ADM-STORES',
        'ADM-PROFILE',
      });
      expect((await repository.fetchOwnProfile()).data, (
        id: _operatorId,
        fullName: null,
      ));
      final stores = await repository.fetchStores();
      expect(stores.data.single.name, 'Toko fixture');
      expect(stores.data.single.packingWeightGrams, 0);
      expect(stores.asOf.isUtc, isTrue);
    },
  );

  test(
    'A2 keeps exact zero and unavailable low stock, and passes catalog filters and cursor',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/functions/v1/admin-catalog-read-v2');
        final body = jsonDecode(request.body);
        if (body['operation'] == 'ADM-METRICS-P') {
          expect(body, {'operation': 'ADM-METRICS-P'});
          return _ready(
            'ADM-METRICS-P',
            {
              'active_products': {'status': 'ready', 'value': 0},
              'low_stock': {'status': 'unavailable', 'value': null},
              'low_stock_threshold': null,
            },
            version: 2,
            scope: 'demo',
          );
        }
        expect(body, {
          'operation': 'ADM-CATALOG-L',
          'category_id': _categoryId,
          'is_active': true,
          'limit': 1,
          'cursor': 'signed-fixture',
        });
        return _ready(
          'ADM-CATALOG-L',
          {
            'items': [_product()],
            'next_cursor': null,
          },
          version: 2,
          scope: 'demo',
        );
      });
      final repository = _repository(client);
      final metrics = await repository.fetchProductMetrics();
      expect(metrics.data.activeProducts, 0);
      expect(metrics.data.lowStock, isNull);
      final page = await repository.fetchCatalog(
        categoryId: _categoryId,
        isActive: true,
        limit: 1,
        cursor: 'signed-fixture',
      );
      final product = page.data.items.single;
      expect(product.stock, 8);
      expect(product.reservedStock, 3);
      expect(product.availableQuantity, 5);
      expect(product.price, isNull);
      expect(product.weightGrams, isNull);
      expect(product.unitLabel, isNull);
      expect(page.data.nextCursor, isNull);
    },
  );

  test(
    'malformed envelopes and out-of-scope or inconsistent rows fail closed',
    () async {
      for (final result in [
        _ready(
          'ADM-CATALOG-L',
          {'items': [], 'next_cursor': null},
          version: 1,
          scope: 'demo',
        ),
        _ready(
          'ADM-CATALOG-L',
          {'items': [], 'next_cursor': null},
          version: 2,
          scope: 'own',
        ),
        _ready(
          'ADM-CATALOG-L',
          {
            'items': [_product(demo: false)],
            'next_cursor': null,
          },
          version: 2,
          scope: 'demo',
        ),
        _ready(
          'ADM-CATALOG-L',
          {
            'items': [_product(available: 8)],
            'next_cursor': null,
          },
          version: 2,
          scope: 'demo',
        ),
      ]) {
        final repository = _repository(MockClient((_) async => result));
        await expectLater(
          repository.fetchCatalog(),
          throwsA(AdminReadFailure.invalidResponse),
        );
      }
      final another = _repository(
        MockClient(
          (_) async => _ready('ADM-PROFILE', {
            'id': _productId,
            'full_name': 'Wrong fixture',
            'role': 'admin',
          }),
        ),
      );
      await expectLater(
        another.fetchOwnProfile(),
        throwsA(AdminReadFailure.invalidResponse),
      );
    },
  );

  test(
    'server status maps to fixed errors and discards body details',
    () async {
      for (final (status, expected) in [
        (401, AdminReadFailure.authRequired),
        (403, AdminReadFailure.forbidden),
        (422, AdminReadFailure.invalidRequest),
        (429, AdminReadFailure.rateLimited),
        (503, AdminReadFailure.unavailable),
        (302, AdminReadFailure.unavailable),
      ]) {
        final repository = _repository(
          MockClient(
            (_) async => http.Response('private fixture detail', status),
          ),
        );
        await expectLater(repository.fetchStores(), throwsA(expected));
      }
    },
  );

  test(
    'a response from a session that ended while reading is discarded',
    () async {
      SupabaseSession? session = _session;
      final arrived = Completer<void>();
      final reply = Completer<http.Response>();
      final repository = _repository(
        MockClient((_) {
          arrived.complete();
          return reply.future;
        }),
        readSession: () => session,
      );
      final pending = repository.fetchOwnProfile();
      await arrived.future;
      session = null;
      final assertion = expectLater(
        pending,
        throwsA(AdminReadFailure.authRequired),
      );
      reply.complete(
        _ready('ADM-PROFILE', {'id': _operatorId, 'role': 'admin'}),
      );
      await assertion;
    },
  );
}
