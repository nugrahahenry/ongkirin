// Called only by the Docker-bound runner. All payment observations are SQL fixtures.
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { execFileSync } from "node:child_process";
import { isUuid } from "../functions/_shared/admin_read.mjs";

const route = "/functions/v1/admin-orders-read-v1";
const metrics = { operation: "ADM-METRICS-O" };
const list = { operation: "ADM-ORDER-L", limit: 1 };
const detail = (id) => ({ operation: "ADM-ORDER-D", id });

export async function checkOrders({ identities, fixture, sql, post, url, apikey, runId }) {
  const [admin, buyer, second, third, excluded] = identities;
  const send = async (body, status = 200) => {
    const result = await post(route, admin.token, body, status);
    if (status !== 200) return result.code;
    assert.equal(result.scope_label, "isolated_demo");
    assert.ok(!/recipient|shipping_address|phone|user_id|transaction_id|snap_token|raw_response/i.test(
      JSON.stringify(result.data)), "Non-public field returned");
    return result.data;
  };
  const grant = (cap) => sql(`insert into ongkirin_admin.operator_capabilities values ('${admin.id}','${cap}');`);
  async function checkout(user) {
    const row = await fixture(user);
    const id = JSON.parse(await sql(row.checkout)).order_id;
    assert.ok(isUuid(id));
    return id;
  }
  const observe = async (id, status, tx, terminal = false) => {
    const event = `select public.apply_verified_payment_v2('${id}',
      encode(sha256(convert_to('${status}-${tx}','UTF8')),'hex'),
      '${tx}','${status}',9500,'accept','IDR','sandbox',${terminal})->>'result';`;
    return sql(event);
  };
  const count = async () => (await send(metrics)).pending_payment;
  await sql(`update public.profiles set role='admin' where id='${admin.id}';`);
  await post(route, null, metrics, 401);
  await post(route, buyer.token, metrics, 403);
  await send(metrics, 403);
  await grant("ADM-CAP");
  await grant("ADM-METRICS-O");
  assert.deepEqual(await count(), { status: "ready", value: 0 });
  await send(list, 403);
  const pending = await checkout(buyer);
  const paid = await checkout(second);
  const expired = await checkout(third);
  const hidden = await checkout(excluded);
  assert.equal((await count()).value, 0);
  await grant("ADM-ORDER-L");
  assert.deepEqual(await send(list), { items: [], next_cursor: null });
  await send(detail(pending), 403);
  await grant("ADM-ORDER-D");
  assert.equal(await send(detail(hidden), 404), await send(detail(randomUUID()), 404));
  const ids = [pending, paid, expired].map((id) => "'" + id + "'").join(",");
  try {
    await sql(`insert into ongkirin_admin.demo_order_cohort
      select id, '${runId}' from public.orders where id in (${ids});
      update public.orders set created_at='2026-01-01 00:00:00.123456+00' where id in (${ids});`);
    assert.equal((await count()).value, 3);
    console.log("PASS isolated cohort, real checkouts, unauthenticated 401, buyer and grant separation 403, uniform 404");
    const page = await send(list);
    assert.ok(page.next_cursor);
    await send({ ...list, cursor: page.next_cursor, status_group: "pending" }, 422);
    await send({ ...list, cursor: page.next_cursor, limit: 2 }, 422);
    const next = await send({ ...list, cursor: page.next_cursor });
    const last = await send({ ...list, cursor: next.next_cursor });
    assert.equal(last.next_cursor, null);
    assert.deepEqual([page, next, last].map((p) => p.items[0].id), [pending, paid, expired].sort().reverse());
    console.log("PASS timestamp ties, signed pagination and filter/limit mismatch");
    const kind = async (id) => (await send(detail(id))).status_kind;
    assert.equal(await kind(pending), "pending");
    await sql(`update public.orders set status='cancelled' where id='${pending}';`);
    assert.equal(await kind(pending), "review");
    await sql(`update public.orders set status='pending', payment_status='refunded' where id='${pending}';`);
    assert.equal(await kind(pending), "review");
    await sql(`update public.orders set payment_status='failed' where id='${pending}';`);
    assert.equal(await kind(pending), "review");
    assert.deepEqual(await count(), { status: "unavailable", value: null });
    await sql(`update public.e3_payment_sessions set state='ready', generation=1, provider_status='deny',
      snap_token='fixture', redirect_url='https://example.invalid',provider_expires_at=now()+interval '1 hour'
      where order_id='${pending}';`);
    assert.equal(await kind(pending), "attemptFailed");
    await sql(`update public.orders set fulfillment_review=true where id='${pending}';`);
    assert.equal(await kind(pending), "review");
    assert.equal((await send(metrics)).fulfillment_review.value, 1);
    await sql(`update public.orders set fulfillment_review=false where id='${pending}';`);
    console.log("PASS unknown resumability, exact unavailable vs zero, retryable failure, review priority");
    const tx = randomUUID();
    assert.equal(await observe(paid, "deny", randomUUID()), "ignored");
    assert.equal(await observe(paid, "capture", tx), "applied");
    assert.equal(await observe(paid, "capture", tx), "duplicate");
    assert.equal(await kind(paid), "paid");
    for (const status of ["shipped", "completed", "processing"]) {
      await sql(`update public.orders set status='${status}' where id='${paid}';`);
      assert.equal(await kind(paid), status === "processing" ? "paid" : status);
    }
    assert.equal(await observe(expired, "expire", randomUUID(), true), "applied");
    assert.equal(await kind(expired), "expired");
    assert.equal((await count()).value, 1);
    assert.equal((await send({ ...list, status_group:"processing" })).items[0].id, paid);
    const stock = () => sql(`select string_agg(status,',' order by status)
      from public.e3_inventory_reservations where order_id in (${ids});`);
    assert.equal(await stock(), "consumed,held,released");
    await sql(`update public.payments set transaction_id='${randomUUID()}' where order_id='${paid}';`);
    assert.equal(await kind(paid), "review");
    await sql(`update public.payments set transaction_id='${tx}' where order_id='${paid}';`);
    assert.equal(await sql(`begin; set local role authenticated;
      select count(*) from public.orders where id in (${ids}); rollback;`), "0");
    assert.equal(await sql(`begin; set local request.jwt.claim.sub='${buyer.id}'; set local role authenticated;
      select count(*) from public.orders where id in (${ids}); rollback;`), "1");
    console.log("PASS cancelled without evidence, refund, shipping, completion and consumer owner RLS");
    console.log("PASS deny to rotated capture, duplicate, mismatch review, terminal expiry, stock and filtered totals");
    if (process.argv.includes("--dart-client")) {
      const bin = process.env.ONGKIRIN_A4_DART_BIN || "dart";
      try {
        const output = execFileSync(bin, ["supabase/verification/ad05_order_client_local.dart"], {
          input: JSON.stringify({ url, apikey, token: admin.token }), encoding: "utf8", timeout: 90000, stdio: "pipe",
        });
        assert.equal(output, "PASS");
      } catch (error) {
        const reason = String(error.stderr ?? "").match(/^A4 failed at [a-z ]+ \([a-zA-Z ]+\)$/);
        throw new Error(reason?.[0] ?? "Local Dart order client failed");
      }
      console.log("PASS Flutter repository metrics, pagination, filtered list, redacted details");
    }
    assert.equal(await stock(), "consumed,held,released");
    await sql(`delete from ongkirin_admin.operator_capabilities where operator_id='${admin.id}' and operation='ADM-ORDER-L';`);
    await send({ ...list, cursor:page.next_cursor },403);
    await post("/auth/v1/logout?scope=local", admin.token, {},204);
    await send(detail(paid),401);
    console.log("PASS cursor replay after removal 403, revoked session 401");
  } finally {
    await sql(`delete from ongkirin_admin.demo_order_cohort where fixture_run='${runId}';`);
  }
}
