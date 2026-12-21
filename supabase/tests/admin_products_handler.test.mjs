// End-to-end test of the admin-products Edge Function handler against the real
// migrations in PGlite. The only fake is the Supabase JS client: auth.getUser
// maps a test token to a user id, and rpc() runs the SQL function as
// service_role exactly like PostgREST would.
import test, { before } from 'node:test';
import assert from 'node:assert/strict';
import { freshDatabase, createUser, asRole } from './db.mjs';
import { createAdminProductsHandler } from '../functions/admin-products/handler.mjs';

const ORIGIN = 'http://localhost:51987';
const BASE = 'https://project.supabase.co/functions/v1/admin-products';
const CASTS = {
  p_actor: 'uuid', p_product_id: 'uuid', p_data: 'jsonb', p_expected_updated_at: 'timestamptz',
  p_hard: 'boolean', p_search: 'text', p_include_inactive: 'boolean', p_limit: 'integer', p_offset: 'integer',
};

let db;
let handle;
let categoryId;
const tokens = new Map();
const rpcCalls = [];

function fakeCreateClient() {
  return {
    auth: {
      async getUser(token) {
        const id = tokens.get(token);
        return id ? { data: { user: { id } }, error: null } : { data: { user: null }, error: { message: 'bad jwt' } };
      },
    },
    async rpc(name, args) {
      rpcCalls.push(name);
      const keys = Object.keys(args);
      const params = keys.map((k) => (CASTS[k] === 'jsonb' ? JSON.stringify(args[k]) : args[k]));
      const sql = `select public.${name}(${keys.map((k, i) => `${k} => $${i + 1}::${CASTS[k]}`).join(', ')}) as r`;
      try {
        const res = await asRole(db, 'service_role', null, (tx) => tx.query(sql, params));
        return { data: res.rows[0].r, error: null };
      } catch (error) {
        return { data: null, error: { message: error.message, details: error.detail ?? null, code: error.code } };
      }
    },
  };
}

const env = new Map([
  ['SUPABASE_URL', 'https://project.supabase.co'],
  ['SUPABASE_SERVICE_ROLE_KEY', 'test-service-key'],
  ['ONGKIRIN_APP_ORIGIN', ORIGIN],
]);

async function call(method, path = '', { token = 'admin-token', body, origin = ORIGIN } = {}) {
  const headers = { origin };
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers['content-type'] = 'application/json';
  const response = await handle(new Request(`${BASE}${path}`, {
    method,
    headers,
    body: body === undefined ? undefined : typeof body === 'string' ? body : JSON.stringify(body),
  }));
  const text = await response.text();
  return { status: response.status, headers: response.headers, body: text ? JSON.parse(text) : null };
}

before(async () => {
  db = await freshDatabase();
  tokens.set('admin-token', await createUser(db, { email: 'admin@test.local', role: 'admin' }));
  tokens.set('user-token', await createUser(db, { email: 'user@test.local' }));
  categoryId = (await db.query(`select id from public.product_categories order by sort_order limit 1`)).rows[0].id;
  handle = createAdminProductsHandler({ env: { get: (k) => env.get(k) }, createClient: fakeCreateClient });
});

test('full CRUD cycle over HTTP: create → list → get → update → archive → hard delete', async () => {
  const created = await call('POST', '', {
    body: { name: 'Bubble Wrap Jumbo', price: 25000, stock: 12, weight_grams: 900, category_id: categoryId, sku: 'HTTP-001' },
  });
  assert.equal(created.status, 201);
  assert.equal(created.headers.get('access-control-allow-origin'), ORIGIN);
  const id = created.body.id;
  assert.equal(created.body.slug, 'bubble-wrap-jumbo');

  const list = await call('GET', '?search=jumbo');
  assert.equal(list.status, 200);
  assert.equal(list.body.total, 1);
  assert.equal(list.body.items[0].id, id);

  const one = await call('GET', `/${id}`);
  assert.equal(one.status, 200);
  assert.equal(one.body.sku, 'HTTP-001');

  const viaQuery = await call('GET', `?id=${id}`);
  assert.equal(viaQuery.body.id, id);

  const updated = await call('PATCH', `/${id}`, { body: { price: 27000, stock: 20, expected_updated_at: one.body.updated_at } });
  assert.equal(updated.status, 200);
  assert.equal(updated.body.price, 27000);
  assert.equal(updated.body.stock, 20);

  const stale = await call('PATCH', `/${id}`, { body: { price: 1, expected_updated_at: one.body.updated_at } });
  assert.equal(stale.status, 409);
  assert.equal(stale.body.code, 'ADMIN_CONFLICT');

  const archived = await call('DELETE', `/${id}`);
  assert.equal(archived.status, 200);
  assert.equal(archived.body.archived, true);
  assert.equal(archived.body.product.is_active, false);

  const deleted = await call('DELETE', `/${id}?hard=true`);
  assert.equal(deleted.status, 200);
  assert.equal(deleted.body.deleted, true);

  const gone = await call('GET', `/${id}`);
  assert.equal(gone.status, 404);
  assert.equal(gone.body.code, 'ADMIN_NOT_FOUND');
});

test('auth: missing token 401, invalid token 401, non-admin 403 — no RPC runs without a valid session', async () => {
  rpcCalls.length = 0;
  assert.equal((await call('GET', '', { token: null })).status, 401);
  assert.equal((await call('GET', '', { token: 'forged' })).status, 401);
  assert.equal(rpcCalls.length, 0);

  const forbidden = await call('POST', '', {
    token: 'user-token',
    body: { name: 'X', price: 1, stock: 1, weight_grams: 1, category_id: categoryId },
  });
  assert.equal(forbidden.status, 403);
  assert.equal(forbidden.body.code, 'ADMIN_FORBIDDEN');
  assert.equal((await call('GET', '', { token: 'user-token' })).status, 403);
});

test('validation errors map to 4xx with the failing field', async () => {
  const missing = await call('POST', '', { body: { name: 'Tanpa berat', price: 1000, stock: 1, category_id: categoryId } });
  assert.equal(missing.status, 422);
  assert.equal(missing.body.code, 'ADMIN_MISSING_FIELD');
  assert.equal(missing.body.field, 'weight_grams');

  const unknown = await call('POST', '', { body: { name: 'X', reserved_stock: 9 } });
  assert.equal(unknown.status, 422);
  assert.equal(unknown.body.field, 'reserved_stock');

  const badPrice = await call('POST', '', { body: { name: 'X', price: -5, stock: 1, weight_grams: 10, category_id: categoryId } });
  assert.equal(badPrice.status, 422);
  assert.equal(badPrice.body.field, 'price');

  assert.equal((await call('POST', '', { body: '{not json' })).status, 400);
  assert.equal((await call('POST', '', { body: '[1,2]' })).status, 422);
  assert.equal((await call('PATCH', '/not-a-uuid', { body: { price: 1 } })).status, 422);
  assert.equal((await call('PATCH', '', { body: { price: 1 } })).status, 422);
  assert.equal((await call('DELETE', '')).status, 422);
  assert.equal((await call('PUT', '')).status, 405);

  const big = await call('POST', '', { body: { name: 'X', description: 'a'.repeat(20000) } });
  assert.equal(big.status, 413);
});

test('duplicate SKU returns 409 ADMIN_DUPLICATE', async () => {
  const body = { name: 'Dup', price: 1000, stock: 1, weight_grams: 10, category_id: categoryId, sku: 'HTTP-DUP' };
  assert.equal((await call('POST', '', { body })).status, 201);
  const dup = await call('POST', '', { body });
  assert.equal(dup.status, 409);
  assert.equal(dup.body.code, 'ADMIN_DUPLICATE');
});

test('CORS: preflight allows admin methods only for the configured origin', async () => {
  const ok = await handle(new Request(BASE, { method: 'OPTIONS', headers: { origin: ORIGIN } }));
  assert.equal(ok.status, 204);
  assert.equal(ok.headers.get('access-control-allow-origin'), ORIGIN);
  assert.match(ok.headers.get('access-control-allow-methods'), /PATCH/);
  assert.match(ok.headers.get('access-control-allow-methods'), /DELETE/);

  const other = await handle(new Request(BASE, { method: 'OPTIONS', headers: { origin: 'https://evil.test' } }));
  assert.equal(other.headers.get('access-control-allow-origin'), null);
});

test('missing server secrets fail closed with 500 BACKEND_NOT_CONFIGURED', async () => {
  const bare = createAdminProductsHandler({ env: { get: () => undefined }, createClient: fakeCreateClient });
  const res = await bare(new Request(BASE, { headers: { Authorization: 'Bearer admin-token' } }));
  assert.equal(res.status, 500);
  assert.equal((await res.json()).code, 'BACKEND_NOT_CONFIGURED');
});
