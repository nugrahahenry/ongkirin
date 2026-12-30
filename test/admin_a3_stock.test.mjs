import test from "node:test";
import assert from "node:assert/strict";
import { handleAdminStock } from "../supabase/functions/admin-stock-v1/handler.mjs";

const actor = "00000000-0000-4000-8000-000000000001";
const session = "00000000-0000-4000-8000-000000000002";
const id = "00000000-0000-4000-8000-000000000003";
const key = "00000000-0000-4000-8000-000000000004";
const correlation = "00000000-0000-4000-8000-000000000005";
const issuer = "http://127.0.0.1:56521/auth/v1";
const claims = {
  iss: issuer, aud: "authenticated", role: "authenticated", session_id: session,
  sub: actor, exp: Math.floor(Date.now() / 1000) + 300,
};
const token = "fixture." + Buffer.from(JSON.stringify(claims)).toString("base64url") + ".fixture";
const change = {
  operation: "ADM-STOCK", id, target_stock: 12, expected_revision: "45",
  idempotency_key: key, reason: "restock",
};
const stock = { id, stock: 12, reserved_stock: 2, available_qty: 10 };
const ready = (data) => ({
  data: { outcome: "ready", as_of: "2026-12-29T00:00:00Z", data },
});

async function invoke(body, overrides = {}) {
  const request = new Request("http://127.0.0.1:56521/functions/v1/admin-stock-v1", {
    method: "POST", headers: { authorization: "Bearer " + token }, body: JSON.stringify(body),
  });
  const response = await handleAdminStock(request, {
    enabled: true, url: "http://kong:8000", issuer,
    getUser: async () => ({ data: { user: { id: actor } } }),
    ...overrides,
  });
  assert.equal(response.headers.get("cache-control"), "no-store");
  return { status: response.status, body: await response.json() };
}

test("A3 requires explicit enablement, local gateway, local issuer and valid subject", async () => {
  let calls = 0;
  for (const overrides of [
    { enabled: undefined }, { enabled: false }, { url: "https://example.invalid" },
    { issuer: "https://example.invalid/auth/v1" },
  ]) {
    const response = await invoke(change, { ...overrides, getUser: () => calls++ });
    assert.equal(response.status, 503);
  }
  const wrongUser = await invoke(change, {
    getUser: async () => ({ data: { user: { id } } }), execute: () => calls++,
  });
  assert.equal(wrongUser.status, 401);
  assert.equal(calls, 0);
});

test("A3 rejects malformed target, revisions, protected fields and free-text reasons before RPC", async () => {
  let calls = 0;
  for (const fields of [
    { target_stock: -1 }, { target_stock: 1.5 }, { target_stock: 2147483648 },
    { target_stock: "12" }, { target_stock: null }, { target_stock: true },
    { id: "product" }, { idempotency_key: undefined }, { idempotency_key: "key" },
    { expected_revision: 45 }, { expected_revision: "0" }, { expected_revision: "045" },
    { expected_revision: "9223372036854775808" }, { reason: "free text" },
    { reserved_stock: 0 }, { stock: 12 }, { is_demo: true }, { is_bundle: false },
    { user_id: actor }, { role: "admin" }, { operation: "ADM-STOCK-GET" },
    { operation: "ADM-EDIT" }, { note: "unexpected" },
  ]) {
    const result = await invoke({ ...change, ...fields }, { execute: () => calls++ });
    assert.equal(result.status, 422, JSON.stringify(fields));
  }
  assert.equal(calls, 0);
});

test("A3 binds the verified actor, session and typed fields and projects only the receipt", async () => {
  for (const outcome of ["applied", "replayed"]) {
    let parameters;
    const result = await invoke(change, { execute: async (args) => {
      parameters = args;
      return ready({
        outcome, correlation_id: correlation, revision: "46", operator_id: actor,
        authoritative_row: { ...stock, unexpected: "private" },
      });
    } });
    assert.deepEqual(parameters, {
      p_user_id: actor, p_session_id: session, p_operation: change.operation,
      p_product_id: id, p_target_stock: 12, p_reason: "restock",
      p_expected_revision: "45", p_idempotency_key: key,
    });
    assert.equal(result.status, 200);
    assert.deepEqual(result.body.data, {
      outcome, correlation_id: correlation, revision: "46", authoritative_row: stock,
    });
  }
});

test("A3 GET preserves exact zero, rejects inconsistent snapshots and stale mutation responses", async () => {
  const query = { operation: "ADM-STOCK-GET", id };
  const empty = { id, stock: 0, reserved_stock: 0, available_qty: 0, revision: "1" };
  const response = await invoke(query, { execute: async () => ready(empty) });
  assert.deepEqual(response.body.data, empty);
  for (const row of [{ ...empty, id: key }, { ...empty, reserved_stock: 1 }, { ...empty, revision: 1 }]) {
    assert.equal((await invoke(query, { execute: async () => ready(row) })).status, 503);
  }
  const stale = await invoke(change, { execute: async () => ready({
    outcome: "applied", correlation_id: correlation, revision: "45", authoritative_row: stock,
  }) });
  assert.equal(stale.status, 503);
});

test("A3 failures never include internal payloads", async () => {
  for (const [outcome, status] of [
    ["forbidden", 403], ["auth_required", 401], ["not_found", 404],
    ["invalid_request", 422], ["conflict", 409], ["unknown", 503],
  ]) {
    const result = await invoke(change, { execute: async () => ({ data: { outcome, detail: "internal" } }) });
    assert.equal(result.status, status);
    assert.equal(result.body.data, null);
    assert.doesNotMatch(JSON.stringify(result.body), /internal/);
  }
  const limited = await invoke(change, { execute: async () => ({ status: 429, error: "private" }) });
  assert.equal(limited.status, 429);
  assert.doesNotMatch(JSON.stringify(limited.body), /private/);
});
