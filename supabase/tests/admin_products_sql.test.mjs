// Runs migrations 001–023 in a disposable PGlite database and exercises the
// admin product CRUD RPCs the way the admin-products Edge Function calls them
// (as service_role with an explicit actor id).
import test, { before } from 'node:test';
import assert from 'node:assert/strict';
import { freshDatabase, createUser, asRole } from './db.mjs';

let db;
let adminId;
let userId;
let unconfirmedAdminId;
let categoryId;
let otherCategoryId;

const svc = (sql, params) => asRole(db, 'service_role', null, (tx) => tx.query(sql, params));
const rpcError = async (sql, params) => {
  try {
    await svc(sql, params);
  } catch (error) {
    return error.message;
  }
  return null;
};
const baseProduct = () => ({
  name: 'Kardus Uji',
  price: 5000,
  stock: 10,
  weight_grams: 200,
  category_id: categoryId,
});

before(async () => {
  db = await freshDatabase();
  adminId = await createUser(db, { email: 'admin@test.local', role: 'admin' });
  userId = await createUser(db, { email: 'user@test.local' });
  unconfirmedAdminId = await createUser(db, { email: 'unconfirmed@test.local', role: 'admin', confirmed: false });
  const { rows } = await db.query(`select id from public.product_categories order by sort_order limit 2`);
  categoryId = rows[0].id;
  otherCategoryId = rows[1].id;
});

test('CREATE: admin creates a product with generated unique slug and audit row', async () => {
  const first = (await svc(`select public.admin_create_product($1, $2::jsonb) as p`, [adminId, baseProduct()])).rows[0].p;
  assert.equal(first.name, 'Kardus Uji');
  assert.equal(first.slug, 'kardus-uji');
  assert.equal(first.price, 5000);
  assert.equal(first.available_stock, 10);
  assert.equal(first.is_active, true);
  assert.equal(first.is_demo, false);

  const second = (await svc(`select public.admin_create_product($1, $2::jsonb) as p`, [adminId, baseProduct()])).rows[0].p;
  assert.equal(second.slug, 'kardus-uji-2');

  const audit = await db.query(`select action from public.admin_product_audit where product_id = $1`, [first.id]);
  assert.deepEqual(audit.rows.map((r) => r.action), ['create']);
});

test('CREATE: validation rejects missing, unknown, and invalid fields', async () => {
  const { weight_grams, ...noWeight } = baseProduct();
  assert.match(await rpcError(`select public.admin_create_product($1, $2::jsonb)`, [adminId, noWeight]), /ADMIN_MISSING_FIELD/);
  assert.match(await rpcError(`select public.admin_create_product($1, $2::jsonb)`, [adminId, { ...baseProduct(), reserved_stock: 5 }]), /ADMIN_INVALID_FIELD/);
  assert.match(await rpcError(`select public.admin_create_product($1, $2::jsonb)`, [adminId, { ...baseProduct(), price: -1 }]), /ADMIN_INVALID_FIELD/);
  assert.match(await rpcError(`select public.admin_create_product($1, $2::jsonb)`, [adminId, { ...baseProduct(), price: 10.5 }]), /ADMIN_INVALID_FIELD/);
  assert.match(await rpcError(`select public.admin_create_product($1, $2::jsonb)`, [adminId, { ...baseProduct(), price: '5000' }]), /ADMIN_INVALID_FIELD/);
  assert.match(await rpcError(`select public.admin_create_product($1, $2::jsonb)`, [adminId, { ...baseProduct(), weight_grams: 0 }]), /ADMIN_INVALID_FIELD/);
  assert.match(await rpcError(`select public.admin_create_product($1, $2::jsonb)`, [adminId, { ...baseProduct(), name: '   ' }]), /ADMIN_INVALID_FIELD/);
  assert.match(await rpcError(`select public.admin_create_product($1, $2::jsonb)`, [adminId, { ...baseProduct(), category_id: '00000000-0000-4000-8000-000000000000' }]), /ADMIN_INVALID_FIELD/);
  assert.match(await rpcError(`select public.admin_create_product($1, $2::jsonb)`, [adminId, { ...baseProduct(), image_url: 'http://insecure.test/a.png' }]), /ADMIN_INVALID_FIELD/);
  assert.match(await rpcError(`select public.admin_create_product($1, $2::jsonb)`, [adminId, { ...baseProduct(), slug: 'Bad Slug' }]), /ADMIN_INVALID_FIELD/);
});

test('CREATE: duplicate SKU is reported as ADMIN_DUPLICATE', async () => {
  await svc(`select public.admin_create_product($1, $2::jsonb)`, [adminId, { ...baseProduct(), sku: 'DUP-1' }]);
  assert.match(await rpcError(`select public.admin_create_product($1, $2::jsonb)`, [adminId, { ...baseProduct(), sku: 'DUP-1' }]), /ADMIN_DUPLICATE/);
});

test('AUTHZ: non-admin, unconfirmed admin, and null actor are forbidden for every operation', async () => {
  for (const actor of [userId, unconfirmedAdminId, null]) {
    assert.match(await rpcError(`select public.admin_create_product($1, $2::jsonb)`, [actor, baseProduct()]), /ADMIN_FORBIDDEN/);
    assert.match(await rpcError(`select public.admin_list_products($1)`, [actor]), /ADMIN_FORBIDDEN/);
  }
  const p = (await svc(`select public.admin_create_product($1, $2::jsonb) as p`, [adminId, baseProduct()])).rows[0].p;
  assert.match(await rpcError(`select public.admin_get_product($1, $2)`, [userId, p.id]), /ADMIN_FORBIDDEN/);
  assert.match(await rpcError(`select public.admin_update_product($1, $2, $3::jsonb)`, [userId, p.id, { price: 1 }]), /ADMIN_FORBIDDEN/);
  assert.match(await rpcError(`select public.admin_delete_product($1, $2)`, [userId, p.id]), /ADMIN_FORBIDDEN/);
});

test('GRANTS: anon and authenticated cannot execute admin RPCs or write products directly', async () => {
  for (const role of ['anon', 'authenticated']) {
    await assert.rejects(
      asRole(db, role, adminId, (tx) => tx.query(`select public.admin_create_product($1, $2::jsonb)`, [adminId, baseProduct()])),
      /permission denied/,
      role,
    );
    await assert.rejects(
      asRole(db, role, adminId, (tx) => tx.query(`insert into public.products(name, slug, price) values ('x','x-direct',1)`)),
      /permission denied/,
      role,
    );
  }
});

test('READ: list includes inactive products, supports search and paging; get returns one', async () => {
  const created = (await svc(`select public.admin_create_product($1, $2::jsonb) as p`, [adminId, { ...baseProduct(), name: 'Lakban Cari Saya', is_active: false }])).rows[0].p;
  const all = (await svc(`select public.admin_list_products($1, $2) as r`, [adminId, 'cari saya'])).rows[0].r;
  assert.equal(all.total, 1);
  assert.equal(all.items[0].id, created.id);
  const activeOnly = (await svc(`select public.admin_list_products($1, $2, false) as r`, [adminId, 'cari saya'])).rows[0].r;
  assert.equal(activeOnly.total, 0);
  const page = (await svc(`select public.admin_list_products($1, null, true, 1, 0) as r`, [adminId])).rows[0].r;
  assert.equal(page.items.length, 1);
  assert.ok(page.total > 1);
  const wildcard = (await svc(`select public.admin_list_products($1, $2) as r`, [adminId, '%'])).rows[0].r;
  assert.equal(wildcard.total, 0, 'search treats % literally');

  const one = (await svc(`select public.admin_get_product($1, $2) as p`, [adminId, created.id])).rows[0].p;
  assert.equal(one.name, 'Lakban Cari Saya');
  assert.match(await rpcError(`select public.admin_get_product($1, $2)`, [adminId, '00000000-0000-4000-8000-000000000000']), /ADMIN_NOT_FOUND/);
});

test('UPDATE: partial update, optimistic concurrency, and immutable fields', async () => {
  const p = (await svc(`select public.admin_create_product($1, $2::jsonb) as p`, [adminId, baseProduct()])).rows[0].p;
  const updated = (await svc(`select public.admin_update_product($1, $2, $3::jsonb, $4) as p`, [
    adminId, p.id, { price: 7500, category_id: otherCategoryId, description: 'baru' }, p.updated_at,
  ])).rows[0].p;
  assert.equal(updated.price, 7500);
  assert.equal(updated.category_id, otherCategoryId);
  assert.equal(updated.name, p.name, 'untouched fields keep their value');

  assert.match(await rpcError(`select public.admin_update_product($1, $2, $3::jsonb, $4)`, [adminId, p.id, { price: 1 }, '2000-01-01T00:00:00Z']), /ADMIN_CONFLICT/);
  assert.match(await rpcError(`select public.admin_update_product($1, $2, $3::jsonb)`, [adminId, p.id, {}]), /ADMIN_EMPTY_UPDATE/);
  assert.match(await rpcError(`select public.admin_update_product($1, $2, $3::jsonb)`, [adminId, p.id, { is_bundle: true }]), /ADMIN_INVALID_FIELD/);
  assert.match(await rpcError(`select public.admin_update_product($1, $2, $3::jsonb)`, [adminId, p.id, { name: null }]), /ADMIN_INVALID_FIELD/);
  assert.match(await rpcError(`select public.admin_update_product($1, $2, $3::jsonb)`, [adminId, p.id, { reserved_stock: 0 }]), /ADMIN_INVALID_FIELD/);
  assert.match(await rpcError(`select public.admin_update_product($1, $2, $3::jsonb)`, [adminId, '00000000-0000-4000-8000-000000000000', { price: 1 }]), /ADMIN_NOT_FOUND/);
});

test('UPDATE: stock cannot drop below units reserved by pending checkouts', async () => {
  const p = (await svc(`select public.admin_create_product($1, $2::jsonb) as p`, [adminId, baseProduct()])).rows[0].p;
  await db.query(`update public.products set reserved_stock = 4 where id = $1`, [p.id]);
  const err = await rpcError(`select public.admin_update_product($1, $2, $3::jsonb)`, [adminId, p.id, { stock: 3 }]);
  assert.match(err, /ADMIN_STOCK_BELOW_RESERVED/);
  const ok = (await svc(`select public.admin_update_product($1, $2, $3::jsonb) as p`, [adminId, p.id, { stock: 4 }])).rows[0].p;
  assert.equal(ok.available_stock, 0);
});

test('DELETE: default archives; archived product disappears from the public catalog', async () => {
  const p = (await svc(`select public.admin_create_product($1, $2::jsonb) as p`, [adminId, baseProduct()])).rows[0].p;
  const visibleBefore = await asRole(db, 'anon', null, (tx) => tx.query(`select id from public.products where id = $1`, [p.id]));
  assert.equal(visibleBefore.rows.length, 1);

  const res = (await svc(`select public.admin_delete_product($1, $2) as r`, [adminId, p.id])).rows[0].r;
  assert.equal(res.archived, true);
  assert.equal(res.product.is_active, false);
  const visibleAfter = await asRole(db, 'anon', null, (tx) => tx.query(`select id from public.products where id = $1`, [p.id]));
  assert.equal(visibleAfter.rows.length, 0);

  const restored = (await svc(`select public.admin_update_product($1, $2, $3::jsonb) as p`, [adminId, p.id, { is_active: true }])).rows[0].p;
  assert.equal(restored.is_active, true);
});

test('DELETE: hard delete works for unused products and is refused for referenced ones', async () => {
  const unused = (await svc(`select public.admin_create_product($1, $2::jsonb) as p`, [adminId, baseProduct()])).rows[0].p;
  const res = (await svc(`select public.admin_delete_product($1, $2, true) as r`, [adminId, unused.id])).rows[0].r;
  assert.equal(res.deleted, true);
  assert.equal((await db.query(`select 1 from public.products where id = $1`, [unused.id])).rows.length, 0);

  const reserved = (await svc(`select public.admin_create_product($1, $2::jsonb) as p`, [adminId, baseProduct()])).rows[0].p;
  await db.query(`update public.products set reserved_stock = 1 where id = $1`, [reserved.id]);
  assert.match(await rpcError(`select public.admin_delete_product($1, $2, true)`, [adminId, reserved.id]), /ADMIN_PRODUCT_IN_USE/);

  const audit = await db.query(`select action from public.admin_product_audit where product_id = $1 order by id`, [unused.id]);
  assert.deepEqual(audit.rows.map((r) => r.action), ['create', 'delete']);
});

test('INTEGRATION: product created by admin is immediately readable by the public catalog API', async () => {
  const p = (await svc(`select public.admin_create_product($1, $2::jsonb) as p`, [adminId, { ...baseProduct(), name: 'Produk Katalog Baru' }])).rows[0].p;
  const rows = await asRole(db, 'anon', null, (tx) =>
    tx.query(`select name, price, weight_grams, category_id from public.products where id = $1 and is_active`, [p.id]),
  );
  assert.deepEqual(rows.rows[0], { name: 'Produk Katalog Baru', price: 5000, weight_grams: 200, category_id: categoryId });
});
