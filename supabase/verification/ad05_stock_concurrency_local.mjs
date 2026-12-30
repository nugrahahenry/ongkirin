// Disposable Supabase only. Run manually, never in the offline Node test suite.
import assert from "node:assert/strict";
import { spawn, execFileSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { setTimeout as pause } from "node:timers/promises";
import { isUuid } from "../functions/_shared/admin_read.mjs";

const project = process.argv[2] ?? "";
const orders = process.argv.includes("--orders");
assert.match(project, orders ? /^ongkirin-ad05-orders-[a-z0-9]{4,12}$/ : /^ongkirin-ad05-stock-[a-z0-9]{4,12}$/);
const localHost = process.platform === "win32"
  ? "npipe:////./pipe/dockerDesktopLinuxEngine" : "unix:///var/run/docker.sock";
const docker = ["--host", localHost];
const db = "supabase_db_" + project;
const gateway = "supabase_kong_" + project;
const port = execFileSync("docker", [...docker, "port", gateway, "8000/tcp"], { encoding: "utf8" })
  .match(/^(?:127\.0\.0\.1|0\.0\.0\.0):(\d+)$/m)?.[1];
assert.ok(port, "Missing local gateway");
const url = "http://127.0.0.1:" + port;
const apikey = orders ? process.env.ONGKIRIN_A4_LOCAL_PUBLISHABLE_KEY : process.env.ONGKIRIN_A3_LOCAL_PUBLISHABLE_KEY;
assert.ok(/^sb_publishable_[\w-]+$/.test(apikey ?? ""), "Missing local publishable key");
const runId = randomUUID();
const psql = [...docker, "exec", "-i", db, "psql", "-U", "postgres", "-XqAt",
  "-v", "ON_ERROR_STOP=1", "-v", "VERBOSITY=sqlstate"];

function session() {
  const child = spawn("docker", psql, { stdio: "pipe" });
  let output = "";
  let errors = "";
  child.stdout.on("data", (chunk) => { output += chunk; });
  child.stderr.on("data", (chunk) => { errors += chunk; });
  const result = new Promise((resolve, reject) => {
    child.on("error", reject);
    child.on("close", (code) => {
      if (code === 0) resolve(output.trim());
      else reject(new Error("Local psql failure " + (errors.match(/\b[A-Z0-9]{5}\b/g)?.at(-1) ?? code)));
    });
  });
  return { child, result };
}

function sql(statement) {
  const { child, result } = session();
  child.stdin.end(statement + "\n");
  return result;
}

async function waitFor(query, label) {
  const deadline = Date.now() + 10000;
  while (Date.now() < deadline) {
    if (await sql(query) === "t") return;
    await pause(80);
  }
  throw new Error("Missing concurrency evidence: " + label);
}

// Hold the winner's actual transaction open. Release only after PostgreSQL
// confirms that a second backend is blocked on that specific connection.
async function race(first, second, label) {
  const winner = session();
  const marker = "stock-" + randomUUID();
  const pid = "(select pid from pg_stat_activity where application_name = '" + marker + "')";
  winner.child.stdin.write("begin; set local idle_in_transaction_session_timeout='30s'; " +
    "set local application_name='" + marker + "'; set local role service_role; " +
    first + "\nselect 'locked';\n");
  let pending;
  // Observe failures immediately while the lock probe is still in progress.
  const firstFailure = winner.result.then(() => { throw new Error(label + " released too early"); });
  try {
    const ready = waitFor("select exists(select from pg_stat_activity where pid = " + pid +
      " and state = 'idle in transaction' and query like '%locked%');", label + " first transaction");
    await Promise.race([ready, firstFailure]);
    pending = second();
    const observed = waitFor("select exists(select from pg_stat_activity where " + pid +
      " = any(pg_blocking_pids(pid)));", label + " wait");
    await Promise.race([observed, firstFailure, pending.then(() => { throw new Error(label + " did not block"); })]);
    winner.child.stdin.end("commit;\n");
    const [raw, follower] = await Promise.all([winner.result, pending]);
    console.log("PASS pg_blocking_pids:", label);
    return [JSON.parse(raw.split("\n")[0]), follower];
  } finally {
    if (!winner.child.stdin.writableEnded) winner.child.stdin.end("rollback;\n");
    await Promise.allSettled([winner.result, pending]);
  }
}

async function post(path, token, body, expected = 200) {
  const headers = { apikey, "content-type": "application/json" };
  if (token) headers.authorization = "Bearer " + token;
  let response;
  try {
    response = await fetch(url + path, {
      method: "POST", headers, redirect: "error", signal: AbortSignal.timeout(18000),
      body: JSON.stringify(body),
    });
  } catch (error) {
    throw new Error(`${body.operation ?? path}: ${error.name === "TimeoutError" ? "timeout" : "network failure"}`);
  }
  assert.equal(response.status, expected, path + " expected " + expected + ", got " + response.status);
  if (expected === 204) return;
  const value = await response.json();
  if (path.startsWith("/functions/")) {
    assert.equal(response.headers.get("cache-control"), "no-store");
    if (expected !== 200) assert.equal(value.data, null);
  }
  return value;
}

async function signup() {
  const result = await post("/auth/v1/signup", null, {
    email: "stock-" + randomUUID() + "@example.invalid",
    password: randomUUID() + "Aa1!",
  });
  assert.ok(isUuid(result.user?.id) && result.access_token, "Fixture signup failed");
  const claims = JSON.parse(Buffer.from(result.access_token.split(".")[1], "base64url"));
  assert.ok(isUuid(claims.session_id));
  return { id: result.user.id, session: claims.session_id, token: result.access_token };
}

const stock = (user, body, status) => post("/functions/v1/admin-stock-v1", user.token, body, status);
const getStock = async (user, id) => (await stock(user, { operation: "ADM-STOCK-GET", id })).data;

async function fixture(buyer) {
  const id = randomUUID();
  const address = randomUUID();
  const store = randomUUID();
  const quote = randomUUID();
  await sql(`
    begin;
    insert into public.addresses(id,user_id,recipient_name,phone,address_line,city,province)
      values ('${address}','${buyer.id}','Fixture','0000000','Fixture','Fixture','Fixture');
    insert into public.stores(id,code,name,district,city,province,address_line,
      rajaongkir_location_id,latitude,longitude,packing_weight_grams,is_active,is_demo)
      values ('${store}','${store}','Fixture','Fixture','Fixture','Fixture','Fixture',1,0,0,10,true,true);
    insert into public.products(id,name,slug,price,stock,category_id,weight_grams,is_demo,is_active)
      select '${id}','Fixture','stock-${id}',4500,4,id,100,true,true
      from public.product_categories order by slug limit 1;
    insert into public.cart_items(user_id,product_id,quantity) values ('${buyer.id}','${id}',1);
    insert into public.e3_checkout_quotes(id,user_id,address_id,store_id,checkout_source,request_hash,
      snapshot,subtotal,shipping_cost,total,expires_at)
    select '${quote}',user_id,'${address}','${store}','cart',repeat('a',64),jsonb_build_object(
      'items',jsonb_build_array(jsonb_build_object('product_id',product_id,'cart_item_id',id,
        'checkout_generation',checkout_generation,'product_name','Fixture','unit_weight_grams',100,
        'quantity',1,'unit_price',4500,'subtotal',4500)),
      'address',jsonb_build_object('recipient_name','Fixture','phone','0000000',
        'address_line','Fixture','city','Fixture','province','Fixture'),
      'store',jsonb_build_object('name','Fixture','packing_weight_grams',10),
      'courier',jsonb_build_object('code','test','name','Fixture','service','Fixture'),
      'origin_id',1,'destination_id',2,'product_weight_grams',100,'packing_weight_grams',10
    ),4500,5000,9500,now()+interval '10 minutes'
    from public.cart_items where product_id='${id}';
    commit;
  `);
  const checkout = `select public.commit_checkout_v2('${buyer.id}','${quote}','${randomUUID()}');`;
  return { id, checkout };
}

function restock(row, target = 9) {
  return { operation: "ADM-STOCK", id: row.id, target_stock: target,
    reason: "restock", expected_revision: row.revision, idempotency_key: randomUUID() };
}

function adjustSql(admin, body) {
  assert.ok(isUuid(body.id) && /^[1-9]\d*$/.test(body.expected_revision));
  assert.ok(Number.isInteger(body.target_stock) && isUuid(body.idempotency_key));
  return `select public.admin_stock_v1('${admin.id}','${admin.session}','ADM-STOCK','${body.id}',
    ${body.target_stock},'restock','${body.expected_revision}','${body.idempotency_key}');`;
}

async function checkInventory(id, total, audits) {
  const state = await sql(`select stock, reserved_stock, stock - reserved_stock,
    (select count(*) from ongkirin_admin.stock_audit where product_id=p.id),
    (select count(*) from public.e3_inventory_reservations
      where product_id=p.id and status='held' and quantity=1),
    (select count(*) from public.order_items where product_id=p.id)
    from public.products p where p.id='${id}';`);
  assert.equal(state, [total, 1, total - 1, audits, 1, 1].join("|"));
}

async function checkCatalog(admin, buyer, reservedProduct) {
  const route = "/functions/v1/admin-catalog-write-v1";
  const send = (body, status) => post(route, admin.token, body, status);
  const prepare = { operation: "ADM-CREATE-GET" };
  await post(route, buyer.token, prepare, 403);
  await send(prepare, 403);
  await sql(`insert into ongkirin_admin.operator_capabilities values
    ('${admin.id}','ADM-CATALOG-L'), ('${admin.id}','ADM-CREATE');`);
  const { categories } = (await send(prepare)).data;
  const draft = {
    operation: "ADM-CREATE", idempotency_key: randomUUID(), sku: "a3-" + runId, slug: "item-" + runId,
    name: "Demo item", category_id: categories[0].id, price: 0, weight_grams: 130,
    unit_label: "lembar", description: "Synthetic description",
  };
  for (const fields of [{ reserved_stock: 1 }, { is_active: true }, { price: -1 },
    { weight_grams: 0 }, { category_id: randomUUID() }, { expected_revision: "1" }]) {
    await send({ ...draft, ...fields }, 422);
  }
  const attempts = await Promise.all([send(draft), send(draft)]);
  assert.deepEqual(attempts.map((x) => x.data.outcome).sort(), ["applied","replayed"]);
  const created = attempts[0].data;
  assert.equal(created.correlation_id, attempts[1].data.correlation_id);
  const id = created.authoritative_row.id;
  assert.ok(isUuid(id));
  assert.equal(created.authoritative_row.is_active, false);
  assert.equal(await sql(`select stock,reserved_stock,is_demo,is_active,is_bundle from public.products where id='${id}';`), "0|0|t|f|f");
  await send({ ...draft, price: 1 }, 409);
  assert.equal((await send({ ...draft, idempotency_key: randomUUID() }, 409)).code, "IDENTITY_CONFLICT");
  const get = { operation: "ADM-EDIT-GET", id };
  await send(get, 403);
  await sql(`insert into ongkirin_admin.operator_capabilities values
    ('${admin.id}','ADM-EDIT'), ('${admin.id}','ADM-ACTIVE');`);
  await send({ ...get, id: runId }, 404);
  const toggle = (product, active) => ({
    id: product.id, expected_revision: product.revision, operation: "ADM-ACTIVE",
    is_active: active, reason: active ? "publish" : "archive", idempotency_key: randomUUID(),
  });
  const load = async (target) => (await send({ operation:"ADM-ACTIVE-GET", id:target })).data.product;
  const before = (await send(get)).data.product;
  assert.equal((await send(toggle(before, true), 422)).code, "INCOMPLETE_PRODUCT");
  const edit = { operation:"ADM-EDIT", id, expected_revision: before.revision,
    idempotency_key: randomUUID(), price: 6500, name: "Edited fixture" };
  await send({ ...edit, stock: 5 }, 422);
  await send({ ...edit, sku: "INVALID" }, 422);
  const saved = (await send(edit)).data;
  assert.equal((await send(edit)).data.correlation_id, saved.correlation_id);
  await send({ ...edit, idempotency_key: randomUUID() }, 409);
  const after = (await send(get)).data.product;
  assert.equal(after.price, 6500);
  assert.equal(after.description, draft.description);
  assert.equal(after.category_id, draft.category_id);
  await stock(admin, restock(await getStock(admin,id), 6));
  await send(toggle(after, true), 409);
  const activate = toggle(await load(id), true);
  await send(activate);
  assert.equal((await send(activate)).data.outcome, "replayed");
  await send({ ...edit, idempotency_key:randomUUID(), expected_revision:(await load(id)).revision, price:0 }, 422);
  console.log("PASS duplicate create, zero-price draft, metadata CAS, partial edit, activation and stock revision");

  const held = await load(reservedProduct);
  assert.equal((await send(toggle(held,false),409)).code, "DEPENDENCY_CONFLICT");
  await checkInventory(reservedProduct,9,1);
  const parent = randomUUID();
  await sql(`insert into public.products(id,slug,name,price,is_active,is_bundle,is_demo)
    values ('${parent}','bundle-${parent}','Fixture bundle',100,true,true,true);
    insert into public.bundle_items values ('${parent}','${id}',1);`);
  const archive = toggle(await load(id),false);
  assert.equal((await send(archive,409)).code, "DEPENDENCY_CONFLICT");
  await sql(`update public.products set is_active=false where id='${parent}';`);
  await send(archive);
  assert.equal((await send(archive)).data.outcome, "replayed");
  assert.equal((await load(id)).is_active, false);
  await send(toggle(await load(id),true));
  assert.equal((await getStock(admin,id)).stock,6);
  assert.equal((await send(draft)).data.correlation_id,created.correlation_id);
  assert.equal(await sql(`select count(*) from ongkirin_admin.catalog_audit where product_id='${id}';`),"5");
  if (process.argv.includes("--dart-client")) {
    const executable = process.env.ONGKIRIN_A3_DART_BIN || "dart";
    let result;
    try {
      result = execFileSync(executable, ["supabase/verification/ad05_admin_client_local.dart"], {
        input: JSON.stringify({ url, apikey, token: admin.token }),
        encoding: "utf8", timeout: 90000, stdio: "pipe",
      });
    } catch (error) {
      const reason = String(error.stderr ?? "").match(/^A3 client failed at [a-z ]+ \([a-zA-Z ]+\)$/);
      throw new Error(reason?.[0] ?? "Cannot run the local Dart client fixture");
    }
    assert.ok(result === "PASS", "Unexpected Dart client result");
    console.log("PASS Flutter repository with local Auth, create retry, edit, stock retry, publish and archive");
  }
  await sql(`delete from ongkirin_admin.operator_capabilities where operator_id='${admin.id}' and operation='ADM-EDIT';`);
  await send(edit,403);
  console.log("PASS held and bundle guards, archive, reactivation, 5 unique audit rows, replay denied after revoke");
  return draft;
}

async function run(admin, buyer, otherBuyer) {
  const first = await fixture(buyer);
  const second = await fixture(otherBuyer);
  const query = { operation: "ADM-STOCK-GET", id: first.id };
  await sql(`
    update public.profiles set role='admin' where id='${admin.id}';
    insert into ongkirin_admin.operator_capabilities values
      ('${admin.id}', 'ADM-CAP'), ('${admin.id}', 'ADM-METRICS-P');`);
  await stock(admin, query, 403);
  await sql(`insert into ongkirin_admin.operator_capabilities values ('${admin.id}', 'ADM-STOCK');`);
  const caps = await post("/functions/v1/admin-read-v1", admin.token, { operation: "ADM-CAP" });
  assert.deepEqual(caps.data.capabilities, ["ADM-CAP", "ADM-METRICS-P", "ADM-STOCK"]);
  const metrics = await post("/functions/v1/admin-catalog-read-v2", admin.token, { operation: "ADM-METRICS-P" });
  const active = await sql("select count(*) from public.products where is_demo and is_active;");
  assert.equal(metrics.data.active_products.value, Number(active));
  console.log("PASS A1 capability list and A2 exact metric on A3 stack");
  const request = restock(await getStock(admin, first.id));
  await stock(buyer, request, 403);
  await stock(admin, { ...request, reserved_stock: 0 }, 422);
  await stock(admin, { ...query, id: randomUUID() }, 404);
  await sql(`insert into public.products(id,name,slug,stock,price,is_demo)
    values ('${runId}','Out of scope','other-${runId}',10,100,false);`);
  await stock(admin, { ...request, id: runId }, 404);
  await sql(`update public.profiles set role='user' where id='${admin.id}';`);
  await stock(admin, request, 403);
  await sql(`update public.profiles set role='admin' where id='${admin.id}';`);
  console.log("PASS admin without grant, buyer, protected fields and scope");

  const aborted = await sql("begin; set local role service_role; " + adjustSql(admin, request) + " rollback;");
  assert.equal(JSON.parse(aborted).data.outcome, "applied");
  assert.equal((await getStock(admin, first.id)).revision, request.expected_revision);
  assert.equal(await sql(`select count(*) from ongkirin_admin.stock_audit where product_id='${first.id}';`), "0");
  console.log("PASS rollback restores stock revision and removes the uncommitted receipt");

  const [applied, order] = await race(adjustSql(admin, request),
    () => sql("set role service_role; " + first.checkout), "restock then E3 checkout");
  assert.equal(JSON.parse(order).idempotent_replay, false);
  assert.equal(applied.data.outcome, "applied");
  const retry = await stock(admin, request);
  assert.deepEqual(retry.data, { ...applied.data, outcome: "replayed" });
  assert.equal(retry.as_of, applied.as_of);
  assert.equal(retry.data.authoritative_row.reserved_stock, 0);
  await stock(admin, { ...request, target_stock: 10 }, 409);
  await stock(admin, { ...request, reason: "correction" }, 409);
  await checkInventory(first.id, 9, 1);
  console.log("PASS replay original snapshot after checkout, one audit, stock 9/1/8");

  const stale = restock(await getStock(admin, second.id));
  const [checkout] = await race(second.checkout, () => stock(admin, stale, 409), "E3 checkout then stale restock");
  assert.equal(checkout.idempotent_replay, false);
  await checkInventory(second.id, 4, 0);
  const fresh = await getStock(admin, second.id);
  assert.notEqual(fresh.revision, stale.expected_revision);
  await stock(admin, { ...restock(fresh, 0), reason: "stocktake" }, 409);
  await checkInventory(second.id, 4, 0);
  console.log("PASS stale revision and below-reservation target rejected, stock 4/1/3");

  const current = restock(fresh);
  const [winner, duplicate] = await race(adjustSql(admin, current),
    () => stock(admin, current), "two identical stock writes");
  assert.equal(winner.data.outcome, "applied");
  assert.deepEqual(duplicate.data, { ...winner.data, outcome: "replayed" });
  await checkInventory(second.id, 9, 1);
  await stock(admin, { ...current, expected_revision: winner.data.revision }, 409);
  const next = await getStock(admin, second.id);
  const later = restock(next, 11);
  const responses = await Promise.all([stock(admin, later), stock(admin, later)]);
  assert.deepEqual(responses.map((r) => r.data.outcome).sort(), ["applied", "replayed"]);
  assert.equal(responses[0].data.correlation_id, responses[1].data.correlation_id);
  assert.deepEqual((await stock(admin, current)).data, duplicate.data);
  await checkInventory(second.id, 11, 2);
  console.log("PASS simultaneous Edge POSTs share one receipt, old retry does not revert stock");

  const draft = process.argv.includes("--catalog") ? await checkCatalog(admin, buyer, first.id) : null;
  await sql(`delete from ongkirin_admin.operator_capabilities
    where operator_id='${admin.id}' and operation='ADM-STOCK';`);
  await stock(admin, current, 403);
  await sql(`insert into ongkirin_admin.operator_capabilities values ('${admin.id}', 'ADM-STOCK');`);
  await post("/auth/v1/logout?scope=local", admin.token, {}, 204);
  await stock(admin, current, 401);
  if (draft) await post("/functions/v1/admin-catalog-write-v1",admin.token,draft,401);
  console.log("PASS replay denied after capability removal and session revocation");
}

const identities = [];
try {
  for (let i = 0; i < 3; i++) identities.push(await signup());
  if (orders) {
    for (let i = 0; i < 2; i++) identities.push(await signup());
    const { checkOrders } = await import("./ad05_orders_local.mjs");
    await checkOrders({ identities, fixture, sql, post, url, apikey, runId });
  } else {
    await run(...identities);
  }
} finally {
  if (identities.length) {
    const ids = identities.map((user) => "'" + user.id + "'").join(",");
    await sql(`delete from ongkirin_admin.operator_capabilities where operator_id in (${ids});
      delete from auth.sessions where user_id in (${ids});`);
  }
}
