// End-to-end backend journey with the REAL Edge Function source and REAL
// migrations (001–026) + demo seed, in a disposable local database:
//
//   register (auth trigger) → address + cart via client RLS paths
//   → courier discovery (cek ongkir) → server quote → commit checkout
//   → Midtrans Snap session → webhook settlement → history + invoice
//
// External providers (RajaOngkir, Midtrans) are fakes that answer with the
// response shapes the functions parse. Supabase Auth (GoTrue) itself is not
// emulated; tokens map to auth.users ids. Remote login is covered by the
// smoke script in supabase/verification.
//
// Run: npm test  (from supabase/tests)
import test, { before } from 'node:test';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import fs from 'node:fs';
import { freshDatabase, createUser, asRole } from './db.mjs';
import { installRuntime, loadFunction } from './edge/runtime.mjs';

const ORIGIN = 'http://localhost:51987';
const SERVER_KEY = 'SB-Mid-server-TEST';
const STORE_LOCATION = 31555; // fake RajaOngkir destination ids
const BUYER_LOCATION = 17549;

const env = new Map([
  ['SUPABASE_URL', 'https://project.supabase.co'],
  ['SUPABASE_SERVICE_ROLE_KEY', 'service-key'],
  ['RAJAONGKIR_API_KEY', 'raja-key'],
  ['MIDTRANS_SERVER_KEY', SERVER_KEY],
  ['MIDTRANS_ENVIRONMENT', 'sandbox'],
  ['ONGKIRIN_APP_ORIGIN', ORIGIN],
]);
const tokens = new Map();
const outbound = [];
const midtransStatus = new Map(); // merchant order id -> status payload
let snapCounter = 0;
let midtransBare404 = false; // when true, status API answers like a broken gateway
let recordedRajaOngkir = null; // when set, the fake answers with a real recorded API response

const fakeRajaOngkir = async (url, init) => {
  if (!url.startsWith('https://rajaongkir.komerce.id/api/v1/calculate/domestic-cost')) return null;
  const form = new URLSearchParams(String(init.body));
  outbound.push({ provider: 'rajaongkir', form: Object.fromEntries(form), key: init.headers.key });
  if (recordedRajaOngkir) return new Response(JSON.stringify(recordedRajaOngkir), { status: 200 });
  const weight = Number(form.get('weight'));
  const perKg = Math.max(1, Math.ceil(weight / 1000));
  const data = form.get('courier').split(':').flatMap((code) => [
    { name: code.toUpperCase(), code, service: 'REG', description: 'Reguler', cost: 10000 * perKg, etd: '2-3 day' },
    { name: code.toUpperCase(), code, service: 'YES', description: 'Yakin Esok Sampai', cost: 18000 * perKg, etd: '1 day' },
  ]);
  return new Response(JSON.stringify({ meta: { code: 200 }, data }), { status: 200 });
};

const fakeMidtrans = async (url, init) => {
  if (url === 'https://app.sandbox.midtrans.com/snap/v1/transactions') {
    const body = JSON.parse(init.body);
    outbound.push({ provider: 'snap', body, auth: init.headers.Authorization });
    snapCounter += 1;
    return new Response(JSON.stringify({
      token: `snap-token-${snapCounter}`,
      redirect_url: `https://app.sandbox.midtrans.com/snap/v4/redirection/snap-token-${snapCounter}`,
    }), { status: 201 });
  }
  const match = url.match(/^https:\/\/api\.sandbox\.midtrans\.com\/v2\/([^/]+)\/status$/);
  if (match) {
    if (midtransBare404) return new Response('not found', { status: 404 });
    const payload = midtransStatus.get(decodeURIComponent(match[1]));
    return new Response(JSON.stringify(payload ?? { status_code: '404' }), { status: payload ? 200 : 404 });
  }
  return null;
};

let db;
let fn;
let buyerId;
let otherId;
let adminId;
let storeId;
let addressId;
let products;

async function call(name, body, token = 'buyer-token') {
  const headers = { origin: ORIGIN, 'content-type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  const response = await fn[name](new Request(`https://project.supabase.co/functions/v1/${name}`, {
    method: 'POST', headers, body: JSON.stringify(body),
  }));
  return { status: response.status, body: await response.json(), cors: response.headers.get('access-control-allow-origin') };
}

function signedNotification({ merchantOrderId, status, gross, statusCode = '200', fraud = 'accept', txId = 'tx-1', extra = {} }) {
  const grossText = `${gross}.00`;
  return {
    ...extra,
    order_id: merchantOrderId,
    status_code: statusCode,
    gross_amount: grossText,
    transaction_status: status,
    fraud_status: fraud,
    transaction_id: txId,
    currency: 'IDR',
    signature_key: crypto.createHash('sha512').update(`${merchantOrderId}${statusCode}${grossText}${SERVER_KEY}`).digest('hex'),
  };
}

const asBuyer = (sql, params, sub = buyerId) => asRole(db, 'authenticated', sub, (tx) => tx.query(sql, params));

before(async () => {
  db = await freshDatabase();
  await db.exec(fs.readFileSync(new URL('../seed/e1_demo_catalog.sql', import.meta.url), 'utf8'));
  // Owner step from the runbook: activate one demo store with a verified RajaOngkir id.
  const store = await db.query(`
    update public.stores set is_active = true, rajaongkir_location_id = $1,
      address_line = 'Jl. Demo No. 1', latitude = -6.158, longitude = 106.905
    where code = 'ONG-NORTH' returning id`, [STORE_LOCATION]);
  storeId = store.rows[0].id;

  // "Register": the auth.users insert fires handle_new_user → profile role 'user'.
  buyerId = await createUser(db, { email: 'buyer@test.local' });
  otherId = await createUser(db, { email: 'other@test.local' });
  tokens.set('buyer-token', buyerId);
  tokens.set('other-token', otherId);
  adminId = await createUser(db, { email: 'admin@test.local', role: 'admin' });
  tokens.set('admin-token', adminId);

  installRuntime({ db, env, tokens, providers: [fakeRajaOngkir, fakeMidtrans] });
  fn = {};
  for (const name of ['create-checkout-quote-v2', 'commit-checkout-v2', 'create-payment-v2', 'refresh-payment-status-v2', 'midtrans-webhook-v2', 'admin-orders']) {
    fn[name] = await loadFunction(name);
  }
  products = (await db.query(`select id, sku, price, stock, weight_grams from public.products where sku in ('PKG-001','PKG-004') order by sku`)).rows;
});

test('1. register: new auth user gets a server-owned profile with role user', async () => {
  const profile = await asBuyer(`select role from public.profiles where id = $1`, [buyerId]);
  assert.deepEqual(profile.rows, [{ role: 'user' }]);
  await assert.rejects(asBuyer(`update public.profiles set role = 'admin' where id = $1`, [buyerId]), /permission denied/);
});

test('2. catalog + address + cart through the same RLS paths the Flutter client uses', async () => {
  const catalog = await asRole(db, 'anon', null, (tx) => tx.query(`select count(*)::int as n from public.products where is_active`));
  assert.ok(catalog.rows[0].n >= 30, 'demo catalog visible to guests');
  const stores = await asBuyer(`select id from public.stores`);
  assert.deepEqual(stores.rows.map((r) => r.id), [storeId], 'only the activated store is visible');

  const address = await asBuyer(`
    insert into public.addresses (user_id, recipient_name, phone, address_line, city, province, postal_code, rajaongkir_location_id)
    values ($1, 'Pembeli Uji', '081200000000', 'Jl. Uji 2', 'Bandung', 'Jawa Barat', '40111', $2) returning id`, [buyerId, BUYER_LOCATION]);
  addressId = address.rows[0].id;

  await asBuyer(`select public.increment_cart_item($1, 2)`, [products[0].id]);
  await asBuyer(`select public.increment_cart_item($1, 1)`, [products[1].id]);
  const cart = await asBuyer(`select product_id, quantity from public.cart_items order by quantity desc`);
  assert.equal(cart.rows.length, 2);

  const foreign = await asBuyer(`select count(*)::int as n from public.cart_items`, [], otherId);
  assert.equal(foreign.rows[0].n, 0, 'other users cannot see this cart');
});

const cartItems = () => [
  { product_id: products[0].id, quantity: 2 },
  { product_id: products[1].id, quantity: 1 },
];
const expectedSubtotal = () => products[0].price * 2 + products[1].price;
const expectedWeight = () => products[0].weight_grams * 2 + products[1].weight_grams + 100; // + store packing

test('3. cek ongkir: courier discovery returns provider services for the server-computed weight', async () => {
  outbound.length = 0;
  const res = await call('create-checkout-quote-v2', {
    checkout_source: 'cart', address_id: addressId, store_id: storeId, items: cartItems(), courier_code: 'jne', discover_only: true,
  });
  assert.equal(res.status, 200, JSON.stringify(res.body));
  assert.equal(res.cors, ORIGIN);
  assert.deepEqual(res.body.services.map((s) => s.service), ['REG', 'YES']);
  assert.equal(outbound.length, 1);
  assert.deepEqual(
    { origin: outbound[0].form.origin, destination: outbound[0].form.destination, weight: outbound[0].form.weight },
    { origin: String(STORE_LOCATION), destination: String(BUYER_LOCATION), weight: String(expectedWeight()) },
  );
  assert.equal(outbound[0].key, 'raja-key', 'API key stays server-side');
});

let quote;
test('4. quote: server prices items and shipping; client never sends totals', async () => {
  const sneaky = await call('create-checkout-quote-v2', {
    checkout_source: 'cart', address_id: addressId, store_id: storeId, items: cartItems(), courier_code: 'jne', courier_service: 'REG', total: 1,
  });
  assert.equal(sneaky.status, 422, 'unknown field (total) is rejected');

  const res = await call('create-checkout-quote-v2', {
    checkout_source: 'cart', address_id: addressId, store_id: storeId, items: cartItems(), courier_code: 'jne', courier_service: 'REG',
  });
  assert.equal(res.status, 201, JSON.stringify(res.body));
  quote = res.body;
  assert.equal(quote.subtotal, expectedSubtotal());
  assert.equal(quote.shipping_cost, 10000);
  assert.equal(quote.total, expectedSubtotal() + 10000);
  assert.equal(quote.weight_grams, expectedWeight());

  const stolen = await call('create-checkout-quote-v2', {
    checkout_source: 'cart', address_id: addressId, store_id: storeId, items: cartItems(), courier_code: 'jne', courier_service: 'REG',
  }, 'other-token');
  assert.equal(stolen.status, 422, 'another user cannot quote with this address');
  assert.equal(stolen.body.code, 'ADDRESS_REGION_UNVERIFIED');
});

let order;
test('5. checkout commit: creates pending order, invoice, reservation; replay is idempotent', async () => {
  const key = crypto.randomUUID();
  const res = await call('commit-checkout-v2', { quote_id: quote.quote_id, idempotency_key: key });
  assert.equal(res.status, 200, JSON.stringify(res.body));
  order = res.body;
  assert.equal(order.status, 'pending');
  assert.equal(order.total, quote.total);
  assert.match(order.invoice_number, /\S+/);

  const replay = await call('commit-checkout-v2', { quote_id: quote.quote_id, idempotency_key: key });
  assert.equal(replay.body.order_id, order.order_id);
  const count = await db.query(`select count(*)::int as n from public.orders where user_id = $1`, [buyerId]);
  assert.equal(count.rows[0].n, 1);

  const reserved = await db.query(`select reserved_stock from public.products where id = $1`, [products[0].id]);
  assert.equal(reserved.rows[0].reserved_stock, 2);
  const otherUser = await call('commit-checkout-v2', { quote_id: quote.quote_id, idempotency_key: crypto.randomUUID() }, 'other-token');
  assert.equal(otherUser.status, 409, 'quote belongs to the buyer only');
});

let snap;
test('6. payment: Snap session uses the server total; second call reuses the same token', async () => {
  outbound.length = 0;
  const res = await call('create-payment-v2', { order_id: order.order_id });
  assert.equal(res.status, 201, JSON.stringify(res.body));
  snap = res.body;
  assert.match(snap.redirect_url, /^https:\/\/app\.sandbox\.midtrans\.com\//);
  const sent = outbound.find((o) => o.provider === 'snap').body;
  assert.equal(sent.transaction_details.gross_amount, quote.total);
  assert.equal(sent.transaction_details.order_id, order.invoice_number);
  assert.equal(sent.item_details.reduce((s, i) => s + i.price * i.quantity, 0), quote.total);
  assert.deepEqual(sent.callbacks, { finish: ORIGIN, unfinish: ORIGIN, error: ORIGIN });

  const again = await call('create-payment-v2', { order_id: order.order_id });
  assert.equal(again.status, 200);
  assert.equal(again.body.token, snap.token);
  assert.equal(outbound.filter((o) => o.provider === 'snap').length, 1, 'no second provider session');

  const foreign = await call('create-payment-v2', { order_id: order.order_id }, 'other-token');
  assert.equal(foreign.status, 409);
});

test('7. webhook: forged signature rejected; settlement marks paid, consumes stock once, clears cart', async () => {
  const forged = { ...signedNotification({ merchantOrderId: order.invoice_number, status: 'settlement', gross: quote.total }), signature_key: 'a'.repeat(128) };
  assert.equal((await call('midtrans-webhook-v2', forged, null)).status, 401);

  const stockBefore = (await db.query(`select stock from public.products where id = $1`, [products[0].id])).rows[0].stock;
  const note = signedNotification({ merchantOrderId: order.invoice_number, status: 'settlement', gross: quote.total });
  const res = await call('midtrans-webhook-v2', note, null);
  assert.equal(res.status, 200, JSON.stringify(res.body));

  const dup = await call('midtrans-webhook-v2', note, null);
  assert.equal(dup.status, 200);
  assert.equal(dup.body.result, 'duplicate');

  const product = (await db.query(`select stock, reserved_stock from public.products where id = $1`, [products[0].id])).rows[0];
  assert.deepEqual(product, { stock: stockBefore - 2, reserved_stock: 0 }, 'stock consumed exactly once');
  const cart = await asBuyer(`select count(*)::int as n from public.cart_items`);
  assert.equal(cart.rows[0].n, 0, 'purchased cart lines cleared');
});

test('8. history + invoice: buyer sees the paid order; other users see nothing', async () => {
  const history = await asBuyer(`select id, invoice_number, status, payment_status, total from public.orders order by created_at desc`);
  assert.equal(history.rows.length, 1);
  assert.equal(history.rows[0].payment_status, 'paid');
  assert.equal(history.rows[0].status, 'processing');
  assert.equal(Number(history.rows[0].total), quote.total);

  const items = await asBuyer(`select product_name, quantity from public.order_items where order_id = $1 order by quantity desc`, [order.order_id]);
  assert.equal(items.rows.length, 2);
  const invoice = await asBuyer(`select invoice_number, status from public.invoices where order_id = $1`, [order.order_id]);
  assert.deepEqual(invoice.rows[0], { invoice_number: order.invoice_number, status: 'paid' });

  const spy = await asBuyer(`select count(*)::int as n from public.orders`, [], otherId);
  assert.equal(spy.rows[0].n, 0);

  const refresh = await call('refresh-payment-status-v2', { order_id: order.order_id });
  assert.equal(refresh.body.result, 'already_paid');
});

test('9. expired payment via status refresh: order cancelled and reserved stock released', async () => {
  await asBuyer(`select public.increment_cart_item($1, 1)`, [products[1].id]);
  const q = await call('create-checkout-quote-v2', {
    checkout_source: 'cart', address_id: addressId, store_id: storeId,
    items: [{ product_id: products[1].id, quantity: 1 }], courier_code: 'jne', courier_service: 'YES',
  });
  assert.equal(q.status, 201, JSON.stringify(q.body));
  const c = await call('commit-checkout-v2', { quote_id: q.body.quote_id, idempotency_key: crypto.randomUUID() });
  assert.equal(c.status, 200, JSON.stringify(c.body));
  assert.equal((await call('create-payment-v2', { order_id: c.body.order_id })).status, 201);
  const reservedBefore = (await db.query(`select reserved_stock from public.products where id = $1`, [products[1].id])).rows[0].reserved_stock;
  assert.equal(reservedBefore, 1);

  midtransStatus.set(c.body.invoice_number, {
    transaction_status: 'expire', status_code: '407', transaction_id: 'tx-exp', gross_amount: `${q.body.total}.00`, currency: 'IDR', fraud_status: '',
  });
  const r = await call('refresh-payment-status-v2', { order_id: c.body.order_id });
  assert.equal(r.status, 200, JSON.stringify(r.body));
  assert.equal(r.body.provider_status, 'expire');

  const o = (await db.query(`select status, payment_status from public.orders where id = $1`, [c.body.order_id])).rows[0];
  assert.equal(o.status, 'cancelled');
  const reservedAfter = (await db.query(`select reserved_stock from public.products where id = $1`, [products[1].id])).rows[0].reserved_stock;
  assert.equal(reservedAfter, 0, 'reservation released');

  const again = await call('refresh-payment-status-v2', { order_id: c.body.order_id });
  assert.equal(again.status, 200, 'expire is idempotent');
  assert.equal(again.body.result, 'duplicate');
});

test('10. pending VA, then denied card, then settlement on the same order still ends paid (retryable attempt)', async () => {
  await asBuyer(`select public.increment_cart_item($1, 1)`, [products[0].id]);
  const q = await call('create-checkout-quote-v2', {
    checkout_source: 'cart', address_id: addressId, store_id: storeId,
    items: [{ product_id: products[0].id, quantity: 1 }], courier_code: 'jne', courier_service: 'REG',
  });
  const c = await call('commit-checkout-v2', { quote_id: q.body.quote_id, idempotency_key: crypto.randomUUID() });
  assert.equal((await call('create-payment-v2', { order_id: c.body.order_id })).status, 201);

  const pendingVa = await call('midtrans-webhook-v2', signedNotification({ merchantOrderId: c.body.invoice_number, status: 'pending', gross: q.body.total, statusCode: '201', fraud: '', txId: 'tx-va' }), null);
  assert.equal(pendingVa.status, 200);
  const deny = await call('midtrans-webhook-v2', signedNotification({ merchantOrderId: c.body.invoice_number, status: 'deny', gross: q.body.total, statusCode: '202', fraud: 'deny', txId: 'tx-d' }), null);
  assert.equal(deny.status, 200);
  let o = (await db.query(`select status, payment_status from public.orders where id = $1`, [c.body.order_id])).rows[0];
  assert.equal(o.status, 'pending', 'deny keeps the order payable');

  const settle = await call('midtrans-webhook-v2', signedNotification({ merchantOrderId: c.body.invoice_number, status: 'settlement', gross: q.body.total, txId: 'tx-s' }), null);
  assert.equal(settle.status, 200);
  o = (await db.query(`select status, payment_status from public.orders where id = $1`, [c.body.order_id])).rows[0];
  assert.deepEqual(o, { status: 'processing', payment_status: 'paid' });
});

test('11. guard rails: unauthenticated and wrong-amount requests are refused', async () => {
  assert.equal((await call('create-checkout-quote-v2', {}, null)).status, 401);
  assert.equal((await call('commit-checkout-v2', {}, 'forged')).status, 401);
  assert.equal((await call('create-payment-v2', { order_id: order.order_id }, null)).status, 401);
  const wrong = await call('midtrans-webhook-v2', signedNotification({ merchantOrderId: order.invoice_number, status: 'settlement', gross: quote.total + 1 }), null);
  assert.equal(wrong.status, 422);
  assert.equal(wrong.body.code, 'AMOUNT_MISMATCH');
});

test('12. contract: quote parses a REAL recorded RajaOngkir response (Kelapa Gading → Dago, JNE)', async () => {
  recordedRajaOngkir = JSON.parse(fs.readFileSync(new URL('./fixtures/rajaongkir_domestic_cost_jne_17641_4917_1060g.json', import.meta.url), 'utf8'));
  try {
    const discover = await call('create-checkout-quote-v2', {
      checkout_source: 'buy_now', address_id: addressId, store_id: storeId,
      items: [{ product_id: products[1].id, quantity: 1 }], courier_code: 'jne', discover_only: true,
    });
    assert.equal(discover.status, 200, JSON.stringify(discover.body));
    assert.ok(discover.body.services.some((s) => s.service === 'REG' && s.cost === 12000));
    assert.ok(discover.body.services.some((s) => s.service === 'JTR<130'), 'service codes with symbols survive');

    const q = await call('create-checkout-quote-v2', {
      checkout_source: 'buy_now', address_id: addressId, store_id: storeId,
      items: [{ product_id: products[1].id, quantity: 1 }], courier_code: 'jne', courier_service: 'REG',
    });
    assert.equal(q.status, 201, JSON.stringify(q.body));
    assert.equal(q.body.shipping_cost, 12000);
    assert.equal(q.body.courier.etd, '1 day');
    assert.equal(q.body.total, products[1].price + 12000);
  } finally {
    recordedRajaOngkir = null;
  }
});

// ---- Payment window, payment method, and invoice document (migration 025) ----

async function newPendingOrder(productIndex = 1, service = 'REG', source = 'buy_now') {
  if (source === 'cart') await asBuyer(`select public.increment_cart_item($1, 1)`, [products[productIndex].id]);
  const q = await call('create-checkout-quote-v2', {
    checkout_source: source, address_id: addressId, store_id: storeId,
    items: [{ product_id: products[productIndex].id, quantity: 1 }], courier_code: 'jne', courier_service: service,
  });
  assert.equal(q.status, 201, JSON.stringify(q.body));
  const c = await call('commit-checkout-v2', { quote_id: q.body.quote_id, idempotency_key: crypto.randomUUID() });
  assert.equal(c.status, 200, JSON.stringify(c.body));
  return { quote: q.body, order: c.body };
}
const reservedOf = async (id) => (await db.query(`select reserved_stock from public.products where id = $1`, [id])).rows[0].reserved_stock;
const orderRow = async (id) => (await db.query(`select status, payment_status, payment_expires_at from public.orders where id = $1`, [id])).rows[0];

let abandoned;
test('13. payment window: new order gets a 24h deadline and Snap is created with the same expiry', async () => {
  const { order: o } = await newPendingOrder(1, 'REG', 'cart');
  abandoned = o;
  const row = await orderRow(o.order_id);
  const hours = (new Date(row.payment_expires_at) - Date.now()) / 3600000;
  assert.ok(hours > 23.9 && hours <= 24, `expected ~24h, got ${hours}`);

  outbound.length = 0;
  assert.equal((await call('create-payment-v2', { order_id: o.order_id })).status, 201);
  const sent = outbound.find((x) => x.provider === 'snap').body;
  assert.equal(sent.expiry.unit, 'minutes');
  assert.ok(sent.expiry.duration >= 1438 && sent.expiry.duration <= 1440, String(sent.expiry.duration));
  assert.match(sent.expiry.start_time, /^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2} \+0700$/);
  await db.query(`select public.expire_unpaid_order_v2($1)`, [o.order_id]); // not expired yet → no-op
  assert.equal((await orderRow(o.order_id)).status, 'pending');
});

test('14. abandoned Snap (no payment method chosen): refresh waits, then expires after the deadline and frees stock', async () => {
  const o = abandoned; // cart checkout from test 13 with a Snap token, never paid
  assert.equal(await reservedOf(products[1].id), 1);
  await asBuyer(`select public.increment_cart_item($1, 1)`, [products[0].id]);
  const blockedQuote = await call('create-checkout-quote-v2', {
    checkout_source: 'cart', address_id: addressId, store_id: storeId,
    items: [{ product_id: products[0].id, quantity: 1 }], courier_code: 'jne', courier_service: 'REG',
  });
  const blocked = await call('commit-checkout-v2', { quote_id: blockedQuote.body.quote_id, idempotency_key: crypto.randomUUID() });
  assert.equal(blocked.body.message, 'E3_ACTIVE_CART_CHECKOUT', 'an abandoned cart checkout blocks the next one');

  const early = await call('refresh-payment-status-v2', { order_id: o.order_id });
  assert.equal(early.status, 200, JSON.stringify(early.body));
  assert.equal(early.body.result, 'pending');
  assert.equal(early.body.retryable, true);
  assert.equal((await orderRow(o.order_id)).status, 'pending');

  await db.query(`update public.orders set payment_expires_at = now() - interval '1 minute' where id = $1`, [o.order_id]);
  // A bare HTTP 404 without Midtrans' own body must not cancel the order.
  midtransBare404 = true;
  try {
    const gateway = await call('refresh-payment-status-v2', { order_id: o.order_id });
    assert.equal(gateway.body.result, 'pending');
    assert.equal((await orderRow(o.order_id)).status, 'pending');
  } finally {
    midtransBare404 = false;
  }

  const late = await call('refresh-payment-status-v2', { order_id: o.order_id });
  assert.equal(late.status, 200, JSON.stringify(late.body));
  assert.equal(late.body.result, 'expired');
  const row = await orderRow(o.order_id);
  assert.deepEqual([row.status, row.payment_status], ['cancelled', 'expired']);
  assert.equal(await reservedOf(products[1].id), 0, 'reservation released');
  const inv = await db.query(`select status from public.invoices where order_id = $1`, [o.order_id]);
  assert.equal(inv.rows[0].status, 'cancelled');

  const pay = await call('create-payment-v2', { order_id: o.order_id });
  assert.equal(pay.status, 409, 'expired order cannot open a new Snap');
  const again = await call('refresh-payment-status-v2', { order_id: o.order_id });
  assert.equal(again.status, 200);
  assert.equal(again.body.result, 'not_payable');

  const retryQuote = await call('create-checkout-quote-v2', {
    checkout_source: 'cart', address_id: addressId, store_id: storeId,
    items: [{ product_id: products[0].id, quantity: 1 }], courier_code: 'jne', courier_service: 'REG',
  });
  const unblocked = await call('commit-checkout-v2', { quote_id: retryQuote.body.quote_id, idempotency_key: crypto.randomUUID() });
  assert.equal(unblocked.status, 200, 'cart checkout is possible again: ' + JSON.stringify(unblocked.body));
});

test('15. sweeper: overdue orders past the grace period are expired; fresh and recently-due ones are kept', async () => {
  const { order: overdue } = await newPendingOrder(1);
  const { order: justDue } = await newPendingOrder(1);
  await db.query(`update public.orders set payment_expires_at = now() - interval '2 hours' where id = $1`, [overdue.order_id]);
  await db.query(`update public.orders set payment_expires_at = now() - interval '10 minutes' where id = $1`, [justDue.order_id]);

  const denied = await asRole(db, 'authenticated', buyerId, (tx) => tx.query(`select public.expire_stale_orders_v2()`)).catch((e) => e);
  assert.ok(denied instanceof Error, 'clients cannot run the sweeper');

  const res = await db.query(`select public.expire_stale_orders_v2(interval '1 hour', 100) as r`);
  assert.equal(res.rows[0].r.expired, 1);
  assert.equal((await orderRow(overdue.order_id)).status, 'cancelled');
  assert.equal((await orderRow(justDue.order_id)).status, 'pending', 'still inside the grace period');
});

let invoiceOrder;
test('16. payment method: first verified paid notification records method + bank; later events never overwrite', async () => {
  const { quote: q, order: o } = await newPendingOrder(0, 'YES');
  invoiceOrder = { quote: q, order: o };
  assert.equal((await call('create-payment-v2', { order_id: o.order_id })).status, 201);
  const settle = await call('midtrans-webhook-v2', signedNotification({
    merchantOrderId: o.invoice_number, status: 'settlement', gross: q.total, txId: 'tx-bca',
    extra: { payment_type: 'bank_transfer', va_numbers: [{ bank: 'bca', va_number: '12345' }] },
  }), null);
  assert.equal(settle.status, 200, JSON.stringify(settle.body));
  let pay = (await db.query(`select payment_type, payment_bank, status from public.payments where order_id = $1`, [o.order_id])).rows[0];
  assert.deepEqual(pay, { payment_type: 'bank_transfer', payment_bank: 'bca', status: 'paid' });

  await call('midtrans-webhook-v2', signedNotification({
    merchantOrderId: o.invoice_number, status: 'capture', gross: q.total, txId: 'tx-bca', statusCode: '200',
    extra: { payment_type: 'credit_card', bank: 'bni' },
  }), null);
  pay = (await db.query(`select payment_type, payment_bank from public.payments where order_id = $1`, [o.order_id])).rows[0];
  assert.deepEqual(pay, { payment_type: 'bank_transfer', payment_bank: 'bca' });
});

test('17. invoice: owner gets the full document; others and anon get nothing', async () => {
  const { quote: q, order: o } = invoiceOrder;
  const res = await asBuyer(`select public.get_my_invoice_v2($1) as inv`, [o.order_id]);
  const inv = res.rows[0].inv;
  assert.equal(inv.invoice_number, o.invoice_number);
  assert.equal(inv.invoice_status, 'paid');
  assert.ok(inv.paid_at);
  assert.equal(inv.order.status, 'processing');
  assert.ok(inv.seller.store_name);
  assert.ok(inv.buyer.name && inv.buyer.address);
  assert.equal(inv.shipping.service, 'YES');
  assert.equal(inv.items.length, 1);
  assert.equal(Number(inv.items[0].subtotal), Number(inv.items[0].unit_price) * inv.items[0].quantity);
  const itemsSum = inv.items.reduce((s, i) => s + Number(i.subtotal), 0);
  assert.equal(Number(inv.amounts.subtotal), itemsSum);
  assert.equal(Number(inv.amounts.total), itemsSum + Number(inv.amounts.shipping_cost));
  assert.equal(Number(inv.amounts.total), q.total);
  assert.deepEqual([inv.payment.method, inv.payment.bank, inv.payment.status], ['bank_transfer', 'bca', 'paid']);

  const spy = await asRole(db, 'authenticated', otherId, (tx) => tx.query(`select public.get_my_invoice_v2($1)`, [o.order_id])).catch((e) => e);
  assert.match(String(spy.message), /INVOICE_NOT_FOUND/);
  const anon = await asRole(db, 'anon', null, (tx) => tx.query(`select public.get_my_invoice_v2($1)`, [o.order_id])).catch((e) => e);
  assert.ok(anon instanceof Error, 'anon cannot call the invoice RPC');

  const unpaid = (await db.query(`select id from public.orders where status = 'cancelled' and user_id = $1 limit 1`, [buyerId])).rows[0];
  const cancelled = (await asBuyer(`select public.get_my_invoice_v2($1) as inv`, [unpaid.id])).rows[0].inv;
  assert.equal(cancelled.invoice_status, 'cancelled');
  assert.equal(cancelled.paid_at, null);
});

// ---- Purchase history: fulfillment lifecycle + timeline (migration 026) ----

async function adminOrders(method, path = '', body, token = 'admin-token') {
  const headers = { origin: ORIGIN, 'content-type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  const response = await fn['admin-orders'](new Request(`https://project.supabase.co/functions/v1/admin-orders${path}`, {
    method, headers, body: body === undefined ? undefined : JSON.stringify(body),
  }));
  return { status: response.status, body: await response.json() };
}
const timeline = async (orderId, sub = buyerId) => (await asRole(db, 'authenticated', sub, (tx) => tx.query(
  `select status, payment_status, actor, note from public.order_status_events where order_id = $1 order by created_at, id`, [orderId]))).rows;

test('18. history timeline: every status change is recorded; only the owner can read it', async () => {
  const { order: o } = invoiceOrder;
  const events = await timeline(o.order_id);
  assert.deepEqual(events.map((e) => `${e.status}/${e.payment_status}`), ['pending/pending', 'processing/paid']);
  assert.ok(events.every((e) => e.actor === 'system'));
  assert.equal((await timeline(o.order_id, otherId)).length, 0, 'other users see no timeline');

  const expired = await timeline(abandoned.order_id);
  assert.deepEqual(expired.map((e) => `${e.status}/${e.payment_status}`), ['pending/pending', 'cancelled/expired']);
  const stamps = (await db.query(`select cancelled_at from public.orders where id = $1`, [abandoned.order_id])).rows[0];
  assert.ok(stamps.cancelled_at, 'cancelled_at stamped');

  const write = await asRole(db, 'authenticated', buyerId, (tx) => tx.query(
    `insert into public.order_status_events (order_id, status, payment_status) values ($1, 'completed', 'paid')`, [o.order_id])).catch((e) => e);
  assert.ok(write instanceof Error, 'clients cannot forge timeline events');
  const forge = await asRole(db, 'authenticated', buyerId, (tx) => tx.query(
    `update public.orders set status = 'completed' where id = $1`, [o.order_id])).catch((e) => e);
  assert.ok(forge instanceof Error, 'clients cannot change order status directly');
});

test('19. admin ships a paid order with a tracking number (resi); guards for non-admin, bad resi, unpaid order', async () => {
  const { order: o } = invoiceOrder;
  assert.equal((await adminOrders('GET', '', undefined, 'buyer-token')).status, 403);
  assert.equal((await adminOrders('GET', '', undefined, null)).status, 401);

  const list = await adminOrders('GET', '?status=processing');
  assert.equal(list.status, 200, JSON.stringify(list.body));
  const row = list.body.items.find((x) => x.id === o.order_id);
  assert.ok(row, 'paid order is in the to-ship list');
  assert.equal(row.item_count, 1);
  assert.ok(row.recipient_name && row.shipping_address);
  assert.ok(list.body.items.every((x) => x.status === 'processing'));

  const bad = await adminOrders('POST', `/${o.order_id}/ship`, { tracking_number: 'x!' });
  assert.equal(bad.status, 422);
  assert.equal(bad.body.field, 'tracking_number');
  const extra = await adminOrders('POST', `/${o.order_id}/ship`, { tracking_number: 'JNE123456', status: 'completed' });
  assert.equal(extra.status, 422);

  const shipped = await adminOrders('POST', `/${o.order_id}/ship`, { tracking_number: 'jne0012345678' });
  assert.equal(shipped.status, 200, JSON.stringify(shipped.body));
  assert.equal(shipped.body.status, 'shipped');
  assert.equal(shipped.body.tracking_number, 'JNE0012345678');
  const replay = await adminOrders('POST', `/${o.order_id}/ship`, { tracking_number: 'JNE0012345678' });
  assert.equal(replay.body.replayed, true);
  const other = await adminOrders('POST', `/${o.order_id}/ship`, { tracking_number: 'JNE9999999' });
  assert.equal(other.status, 409);

  const cancelled = await adminOrders('POST', `/${abandoned.order_id}/ship`, { tracking_number: 'JNE1111111' });
  assert.equal(cancelled.status, 409, 'expired order cannot be shipped');
  const missing = await adminOrders('POST', `/${crypto.randomUUID()}/ship`, { tracking_number: 'JNE1111111' });
  assert.equal(missing.status, 404);
  const audit = await db.query(`select action, actor from public.admin_order_audit where order_id = $1`, [o.order_id]);
  assert.deepEqual(audit.rows, [{ action: 'ship', actor: adminId }]);
});

test('20. buyer confirms receipt: shipped -> completed; timeline shows admin and buyer steps', async () => {
  const { order: o } = invoiceOrder;
  const notMine = await asRole(db, 'authenticated', otherId, (tx) => tx.query(`select public.confirm_order_received($1)`, [o.order_id])).catch((e) => e);
  assert.match(String(notMine.message), /ORDER_NOT_FOUND/);
  const notShipped = await asBuyer(`select public.confirm_order_received($1)`, [order.order_id]).catch((e) => e);
  assert.match(String(notShipped.message), /ORDER_NOT_SHIPPED/, 'processing order cannot be confirmed yet');

  const done = (await asBuyer(`select public.confirm_order_received($1) as r`, [o.order_id])).rows[0].r;
  assert.equal(done.status, 'completed');
  const again = (await asBuyer(`select public.confirm_order_received($1) as r`, [o.order_id])).rows[0].r;
  assert.equal(again.replayed, true);

  const events = await timeline(o.order_id);
  assert.deepEqual(events.map((e) => [e.status, e.actor, e.note]), [
    ['pending', 'system', null],
    ['processing', 'system', null],
    ['shipped', 'admin', 'resi JNE0012345678'],
    ['completed', 'buyer', 'pesanan diterima'],
  ]);
  const row = (await asBuyer(`select status, tracking_number, shipped_at, completed_at from public.orders where id = $1`, [o.order_id])).rows[0];
  assert.equal(row.tracking_number, 'JNE0012345678');
  assert.ok(row.shipped_at && row.completed_at);
});

test('21. auto-complete: shipments older than 7 days complete automatically; history groups by status', async () => {
  assert.equal((await adminOrders('POST', `/${order.order_id}/ship`, { tracking_number: 'JNE7777777' })).status, 200);
  const res0 = await db.query(`select public.complete_stale_shipments_v2() as r`);
  assert.equal(res0.rows[0].r.completed, 0, 'fresh shipment is not auto-completed');
  await db.query(`update public.orders set shipped_at = now() - interval '8 days' where id = $1`, [order.order_id]);
  const denied = await asBuyer(`select public.complete_stale_shipments_v2()`).catch((e) => e);
  assert.ok(denied instanceof Error, 'clients cannot run auto-complete');
  const res = await db.query(`select public.complete_stale_shipments_v2() as r`);
  assert.equal(res.rows[0].r.completed, 1);
  const last = (await timeline(order.order_id)).at(-1);
  assert.deepEqual([last.status, last.actor, last.note], ['completed', 'system', 'otomatis selesai']);

  // The query the Flutter history screen runs (owner-scoped through RLS).
  const history = await asBuyer(`select status, count(*)::int as n from public.orders group by status order by status`);
  const byStatus = Object.fromEntries(history.rows.map((r) => [r.status, r.n]));
  assert.equal(byStatus.completed, 2);
  assert.ok(byStatus.cancelled >= 2);
  const spy = await asRole(db, 'authenticated', otherId, (tx) => tx.query(`select count(*)::int as n from public.orders`));
  assert.equal(spy.rows[0].n, 0);
});
