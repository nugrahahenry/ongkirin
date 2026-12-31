import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ongkirin/core/config/supabase_config.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/repositories/admin_read_repository.dart';
import 'package:ongkirin/features/admin/presentation/admin_photo_gallery.dart';
import 'package:ongkirin/features/admin/presentation/admin_preview_state.dart';
import 'package:ongkirin/features/admin/presentation/admin_product_list.dart';

const productId = '00000000-0000-4000-8000-000000000101';
const first = '00000000-0000-4000-8000-000000000102';
const second = '00000000-0000-4000-8000-000000000103';
const product = AdminReferenceProduct(
  id: productId,
  sku: 'PKG-030',
  name: 'Special Gift Kit',
  category: 'Paket',
  unit: 'kit',
  isBundle: true,
);
const origin = 'http://127.0.0.1:56821';

class GalleryFixture {
  List<String> ids;
  final calls = <Map<String, dynamic>>[];
  int revision = 1;
  int? failure;
  bool wrongProduct = false;
  GalleryFixture(this.ids);

  late final client = MockClient((request) async {
    expect(request.url.toString(), '$origin/functions/v1/admin-photos-local');
    final fields = jsonDecode(request.body) as Map<String, dynamic>;
    calls.add(fields);
    final op = fields['operation'];
    if (failure != null) {
      final status = failure!;
      failure = null;
      return http.Response('private error', status);
    }
    if (op != 'ADM-PHOTO-L') {
      expect(fields['expected_revision'], revision.toString());
      expect(fields['idempotency_key'], isNotEmpty);
      revision++;
    }
    if (op == 'ADM-PHOTO-ADD') ids = [...ids, ids.isEmpty ? first : second];
    if (op == 'ADM-PHOTO-SORT') ids = List<String>.from(fields['order']);
    final path = wrongProduct ? first : productId;
    return http.Response(
      jsonEncode({
        'operation': op,
        'scope_label': 'demo',
        'data_status': 'ready',
        'schema_version': 1,
        'as_of': '2026-12-28T15:00:00.000Z',
        'data': {
          'product_id': productId,
          'revision': '$revision',
          'result': op == 'ADM-PHOTO-L' ? 'ready' : 'applied',
          'items': [
            for (final id in ids)
              {
                'id': id,
                'url':
                    '$origin/storage/v1/object/public/product-photos/$path/$id.jpg',
              },
          ],
        },
      }),
      200,
    );
  });

  late final repository = AdminReadRepository(
    client: client,
    enabled: true,
    origin: Uri.parse(origin),
    publishableKey: 'sb_publishable_fixture',
    readSession: () =>
        const SupabaseSession(accessToken: 'fixture', userId: first),
  );
}

Future<void> open(
  WidgetTester tester,
  GalleryFixture fixture, {
  double width = 920,
  double scale = 1,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(fixture.client.close);
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: AdminPhotoGallery(
          product: product,
          repository: fixture.repository,
          pickPhoto: () async => base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('gallery rejects hosts outside the dedicated stack', () async {
    final fixture = GalleryFixture([]);
    addTearDown(fixture.client.close);
    final repo = AdminReadRepository(
      client: fixture.client,
      enabled: true,
      origin: Uri.parse('https://example.invalid'),
      publishableKey: 'sb_publishable_fixture',
      readSession: () => null,
    );
    expect(repo.photosEnabled, isFalse);
    await expectLater(
      repo.fetchGallery(productId),
      throwsA(AdminReadFailure.unavailable),
    );
    expect(fixture.calls, isEmpty);
  });

  testWidgets('bundle photo management never enables stock and edit actions', (
    tester,
  ) async {
    AdminReferenceProduct? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AdminProductList(
              state: AdminReadState.ready(const [product]),
              local: true,
              onPhotos: (value) => opened = value,
              onEdit: (_) => fail('edit'),
              onStock: (_) => fail('stock'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Kelola foto'));
    await tester.tap(find.text('Kelola foto'));
    expect(opened, product);
    expect(find.text('Atur stok'), findsNothing);
  });

  if (!SupabaseConfig.localPhotos) return;
  test('gallery rejects another SKU storage object', () async {
    final f = GalleryFixture([first])..wrongProduct = true;
    addTearDown(f.client.close);
    await expectLater(
      f.repository.fetchGallery(productId),
      throwsA(AdminReadFailure.invalidResponse),
    );
  });

  testWidgets('preview, cancel, upload, replace and preserve target ID', (
    tester,
  ) async {
    final f = GalleryFixture([]);
    await open(tester, f);
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('Tambah foto');
    await tap('Batal');
    expect(f.calls, hasLength(1));
    await tap('Tambah foto');
    await tap('Unggah');
    expect(f.calls.last['operation'], 'ADM-PHOTO-ADD');
    expect(f.calls.last.containsKey('target'), isFalse);
    expect(find.text('Utama'), findsOneWidget);
    await tap('Ganti foto');
    await tap('Ganti');
    expect(f.calls.last['operation'], 'ADM-PHOTO-REPLACE');
    expect(f.calls.last['target'], first);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'cover selection and moving reuse the request key after a timeout',
    (tester) async {
      final f = GalleryFixture([first, second]);
      await open(tester, f);
      await tester.tap(find.text('Foto 2'));
      await tester.pumpAndSettle();
      f.failure = 503;
      await tester.tap(find.text('Jadikan utama'));
      await tester.pumpAndSettle();
      final attempt = f.calls.last;
      expect(find.text('private error'), findsNothing);
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(f.calls.last, attempt);
      expect(f.ids, [second, first]);
      await tester.tap(find.byTooltip('Naikkan foto 2'));
      await tester.pumpAndSettle();
      expect(f.ids, [first, second]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('stale revision requires reload and 320px large text fits', (
    tester,
  ) async {
    final f = GalleryFixture([first, second]);
    await open(tester, f, width: 320, scale: 2);
    final move = find.byTooltip('Turunkan foto 1');
    await tester.ensureVisible(move);
    f.failure = 409;
    await tester.tap(move);
    await tester.pumpAndSettle();
    expect(find.text('Muat ulang'), findsOneWidget);
    expect(find.text('Coba lagi'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
