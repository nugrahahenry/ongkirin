// Called by the disposable A3 runner. Session material only crosses stdin.
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:ongkirin/core/idempotency_key.dart';
import 'package:ongkirin/data/models/admin_read.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/repositories/admin_read_repository.dart';

void check(bool valid) {
  if (!valid) throw StateError('Unexpected local catalog result');
}

Future<void> main() async {
  final client = http.Client();
  var step = 'configuration';
  try {
    final config =
        jsonDecode(await stdin.transform(utf8.decoder).join()) as Map;
    final session = SupabaseSession.fromStored(
      accessToken: config['token'] as String,
    );
    final repository = AdminReadRepository(
      client: client,
      origin: Uri.parse(config['url'] as String),
      publishableKey: config['apikey'] as String,
      readSession: () => session,
      enabled: true,
    );
    step = 'capabilities';
    final allowed = (await repository.fetchCapabilities()).data;
    check(
      allowed.containsAll({
        'ADM-CATALOG-L',
        'ADM-CREATE',
        'ADM-EDIT',
        'ADM-ACTIVE',
        'ADM-STOCK',
      }),
    );
    step = 'create';
    final form = (await repository.fetchEditor(AdminAction.create, null)).data;
    final key = newIdempotencyKey();
    final sku = 'UI-${key.toUpperCase()}';
    Future<void> create() => repository.saveProduct(
      current: null,
      sku: sku,
      slug: 'ui-$key',
      details: (
        name: 'Fixture Flutter',
        categoryId: form.categories.keys.first,
        price: 0,
        unit: 'pcs',
        weight: 10,
        description: '',
      ),
      key: key,
    );
    await create();
    await create();
    step = 'catalog';
    final created = <AdminCatalogProduct>[];
    String? cursor;
    do {
      final page = (await repository.fetchCatalog(
        limit: 50,
        cursor: cursor,
      )).data;
      created.addAll(page.items.where((row) => row.sku == sku));
      cursor = page.nextCursor;
    } while (cursor != null);
    final item = created.single;
    check(!item.isActive && item.stock == 0);
    Future<AdminEditableProduct> read(AdminAction action) async =>
        (await repository.fetchEditor(action, item.id)).data.product!;
    step = 'edit';
    final draft = await read(AdminAction.edit);
    final details = draft.details;
    await repository.saveProduct(
      current: draft,
      key: newIdempotencyKey(),
      details: (
        name: details.name,
        categoryId: details.categoryId,
        price: 3500,
        unit: details.unit,
        weight: details.weight,
        description: details.description,
      ),
    );
    step = 'restock';
    final original = (await repository.fetchStock(item.id)).data;
    final stockKey = newIdempotencyKey();
    for (var attempt = 0; attempt < 2; attempt++) {
      await repository.adjustStock(
        current: original,
        target: 7,
        reason: 'restock',
        key: stockKey,
      );
    }
    step = 'publish and archive';
    for (final active in [true, false]) {
      final current = await read(AdminAction.visibility);
      check(current.active != active && current.details.price == 3500);
      await repository.changeVisibility(
        current: current,
        key: newIdempotencyKey(),
      );
      check((await read(AdminAction.visibility)).active == active);
    }
    check((await repository.fetchStock(item.id)).data.stock == 7);
    stdout.write('PASS');
  } catch (error) {
    final kind = error is AdminReadFailure ? error.name : 'unexpected result';
    stderr.write('A3 client failed at $step ($kind)');
    exitCode = 1;
  } finally {
    client.close();
  }
}
