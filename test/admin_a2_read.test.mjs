import assert from "node:assert/strict";
import test from "node:test";
import { handleAdminA2, importAdminCursorKey } from "../supabase/functions/admin-catalog-read-v2/handler.mjs";

const subject = "00000000-0000-4000-8000-000000000002";
const session = "00000000-0000-4000-8000-000000000102";
const category = "00000000-0000-4000-8000-000000000031";
const product = { id: "00000000-0000-4000-8000-000000000071", slug: "kemasan-å", is_demo: true };
const issuer = "https://fixture.example.invalid/auth/v1";
const asOf = "2026-12-28T15:00:00.000Z";
const cursorKey = await importAdminCursorKey("fixture only - not a real signing credential");
const unexpected = () => assert.fail("Unexpected upstream call");
const list = { operation: "ADM-CATALOG-L", category_id: category, is_active: false, limit: 1 };

function request(body, user = subject) {
  const claims = {
    iss: issuer, aud: "authenticated", role: "authenticated",
    exp: Math.floor(Date.now() / 1000) + 300, sub: user, session_id: session,
  };
  const token = "fixture." + Buffer.from(JSON.stringify(claims)).toString("base64url") + ".fixture";
  return new Request("https://fixture.example.invalid/admin-catalog-read-v2", {
    method: "POST",
    headers: { authorization: "Bearer " + token, "content-type": "application/json" },
    body: JSON.stringify(body),
  });
}

function call(body, overrides = {}, user = subject) {
  return handleAdminA2(request(body, user), {
    issuer,
    cursorKey,
    enabled: true,
    getUser: async () => ({ data: { user: { id: user, user_metadata: { role: "admin" } } } }),
    read: unexpected,
    ...overrides,
  });
}

test("A2 requires an explicit gate and a cursor secret before touching Auth", async () => {
  assert.equal(importAdminCursorKey("short"), null);
  for (const config of [{ enabled: false }, { cursorKey: null }]) {
    const response = await call(list, { getUser: unexpected, ...config });
    assert.equal(response.status, 503);
    assert.equal((await response.json()).data, null);
  }
});

test("A2 returns exact zero and unavailable low stock independently", async () => {
  const expected = {
    active_products: { status: "ready", value: 0 },
    low_stock: { status: "unavailable", value: null },
    low_stock_threshold: null,
  };
  const response = await call({ operation: "ADM-METRICS-P" }, {
    read: async (params) => {
      assert.equal(params.p_user_id, subject);
      assert.equal(params.p_session_id, session);
      assert.equal(params.p_operation, "ADM-METRICS-P");
      return { data: { outcome: "ready", as_of: asOf, data: expected } };
    },
  });
  assert.equal(response.status, 200);
  assert.equal(response.headers.get("cache-control"), "no-store");
  assert.deepEqual(await response.json(), {
    schema_version: 2, operation: "ADM-METRICS-P", scope_label: "demo",
    as_of: asOf, data_status: "ready", data: expected,
  });
});

test("A2 signs a deterministic page anchor and validates filter and account binding", async () => {
  const response = await call(list, {
    read: async (params) => {
      assert.deepEqual(params, {
        p_user_id: subject, p_session_id: session, p_operation: "ADM-CATALOG-L",
        p_category_id: category, p_is_active: false, p_limit: 1, p_after_slug: null, p_after_id: null,
      });
      return { data: { outcome: "ready", as_of: asOf, data: {
        items: [product], next_anchor: { slug: product.slug, id: product.id },
      } } };
    },
  });
  assert.equal(response.status, 200);
  const first = (await response.json()).data;
  assert.deepEqual(first.items, [product]);
  assert.deepEqual(Object.keys(first), ["items", "next_cursor"]);
  const cursor = first.next_cursor;
  const [encoded, mac] = cursor.split(".");
  assert.doesNotMatch(Buffer.from(encoded, "base64url").toString(), new RegExp(subject));

  const next = await call({ ...list, cursor }, {
    read: async (params) => {
      assert.equal(params.p_after_slug, product.slug);
      assert.equal(params.p_after_id, product.id);
      return { data: { outcome: "ready", as_of: asOf, data: { items: [], next_anchor: null } } };
    },
  });
  assert.deepEqual((await next.json()).data, { items: [], next_cursor: null });

  const tampered = encoded + "." + (mac[0] === "a" ? "b" : "a") + mac.slice(1);
  for (const body of [
    { ...list, cursor: tampered }, { ...list, cursor, is_active: true },
    { ...list, cursor, limit: 2 }, { ...list, cursor, category_id: product.id },
  ]) {
    const denied = await call(body);
    assert.equal(denied.status, 422);
  }
  const anotherOperator = await call({ ...list, cursor }, {}, product.id);
  assert.equal(anotherOperator.status, 422);
});

test("A2 rejects order operations, caller-selected scope, and invalid list requests", async () => {
  for (const body of [
    { operation: "ADM-ORDER-L" },
    { operation: "ADM-METRICS-P", threshold: 0 },
    { ...list, scope_label: "production" }, { ...list, p_user_id: product.id },
    { ...list, category_id: "not-an-id" }, { ...list, is_active: "false" },
    { ...list, limit: 51 }, { ...list, limit: null }, { ...list, cursor: "x".repeat(13000) },
  ]) {
    const response = await call(body);
    assert.equal(response.status, 422);
    assert.equal((await response.json()).code, "INVALID_REQUEST");
  }
});

test("A2 ignores role claims, reflects DB revocation, and rejects rows outside demo scope", async () => {
  for (const [data, status] of [
    [{ outcome: "auth_required" }, 401],
    [{ outcome: "forbidden" }, 403],
    [{ outcome: "invalid_request" }, 422],
    [{ outcome: "ready", as_of: asOf, data: { items: [{ ...product, is_demo: false }], next_anchor: null } }, 503],
  ]) {
    const response = await call(list, { read: async () => ({ data }) });
    assert.equal(response.status, status);
    assert.equal((await response.json()).data, null);
  }
});
