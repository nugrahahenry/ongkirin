import test from "node:test";
import assert from "node:assert/strict";
import { handleAdminCatalogWrite } from "../supabase/functions/admin-catalog-write-v1/handler.mjs";

const issuer = "http://127.0.0.1:56621/auth/v1";
const actor = crypto.randomUUID();
const session = crypto.randomUUID();
const category = crypto.randomUUID();
const product = crypto.randomUUID();
const claims = {
  sub: actor, session_id: session, iss: issuer, aud: "authenticated", role: "authenticated",
  exp: Math.floor(Date.now() / 1000) + 300,
};
const token = "fixture." + Buffer.from(JSON.stringify(claims)).toString("base64url") + ".fixture";
const create = {
  operation: "ADM-CREATE", name: "  Kardus  ", sku: "box-1", slug: "BOX-1",
  category_id: category, unit_label: "pcs", price: 0, weight_grams: 25, idempotency_key: crypto.randomUUID(),
};
const edit = {
  operation: "ADM-EDIT", id: product, name: "Kardus S", expected_revision: "2", idempotency_key: crypto.randomUUID(),
};

async function invoke(body, dependencies = {}) {
  const request = new Request("http://127.0.0.1:56621/functions/v1/admin-catalog-write-v1", {
    method: "POST", headers: { authorization: "Bearer " + token }, body: JSON.stringify(body),
  });
  return handleAdminCatalogWrite(request, {
    enabled: true, url: "http://kong:8000", issuer, getUser: async () => ({ data: { user: { id: actor } } }),
    ...dependencies,
  });
}

test("catalog writes bind session, normalize identity, and project a minimal receipt", async () => {
  let input;
  const response = await invoke(create, { execute: async (args) => {
    input = args;
    return { data: {
      outcome: "ready", as_of: "2026-12-30T00:00:00Z", data: {
        outcome: "applied", revision: "2", correlation_id: crypto.randomUUID(),
        authoritative_row: { id: product, is_active: false, internal: "hidden" },
      },
    } };
  } });
  assert.equal(response.status, 200);
  assert.equal(input.p_user_id, actor);
  assert.equal(input.p_session_id, session);
  assert.equal(input.p_product_id, null);
  assert.equal(input.p_expected_revision, null);
  assert.deepEqual(input.p_fields, {
    name: "Kardus", sku: "BOX-1", slug: "box-1", category_id: category, unit_label: "pcs", price: 0, weight_grams: 25,
  });
  assert.deepEqual((await response.json()).data.authoritative_row, { id: product, is_active: false });
});

test("catalog rejects hosted targets and untrusted fields before RPC", async () => {
  let calls = 0;
  const dependencies = { execute: async () => { calls++; } };
  for (const override of [{ enabled: false }, { issuer: "https://example.invalid/auth/v1" },
    { url: "https://example.invalid" }]) {
    assert.equal((await invoke(create, { ...dependencies, ...override })).status, 503);
  }
  for (const fields of [
    { is_demo: true }, { is_bundle: true }, { stock: 100 }, { reserved_stock: 1 }, { is_active: true },
    { expected_revision: "1" }, { price: 0.5 }, { price: "1000" }, { price: 2 ** 53 }, { weight_grams: 0 },
    { category_id: "name" }, { slug: "Bad slug" }, { sku: "" }, { name: "  " }, { image_url: "https://example.invalid" },
  ]) assert.equal((await invoke({ ...create, ...fields }, dependencies)).status, 422);
  for (const fields of [{ sku: "SKU" }, { slug: "item" }, { expected_revision: 2 }, { name: undefined }]) {
    assert.equal((await invoke({ ...edit, ...fields }, dependencies)).status, 422);
  }
  for (const invalid of [
    { ...edit, operation: "ADM-ACTIVE", name: undefined, is_active: true, reason: "archive" },
    { operation: "ADM-ACTIVE-GET", id: product, role: "admin" },
    { operation: "ADM-CREATE-GET", id: product }, { operation: "ADM-DELETE", id: product },
  ]) assert.equal((await invoke(invalid, dependencies)).status, 422);
  assert.equal(calls, 0);
});

test("catalog sends only the edit patch and sanitizes conflicts", async () => {
  let args;
  const response = await invoke(edit, { execute: async (input) => {
    args = input;
    return { data: { outcome: "catalog_conflict", detail: "private" } };
  } });
  assert.deepEqual(args.p_fields, { name: edit.name });
  assert.equal(response.status, 409);
  assert.equal((await response.json()).data, null);
});
