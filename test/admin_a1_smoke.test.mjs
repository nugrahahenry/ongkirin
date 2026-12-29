import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { runA1Smoke } from "../supabase/verification/admin_a1_smoke.mjs";
import { handleAdminA1 } from "../supabase/functions/admin-read-v1/handler.mjs";
import { handleAdminA2, importAdminCursorKey } from "../supabase/functions/admin-catalog-read-v2/handler.mjs";

const fixture = JSON.parse(readFileSync(
  new URL("../supabase/verification/ad05_read_contract_v1.json", import.meta.url),
  "utf8",
));
const adminProfile = fixture.a1.find((entry) => entry.operation === "ADM-PROFILE").data;
const store = fixture.store_item_shape_fixture;
const cursorKey = await importAdminCursorKey("synthetic smoke test fixture, not a deployment secret");
const { available_quantity, ...productDto } = fixture.future_read_only
  .find((entry) => entry.operation === "ADM-CATALOG-L").data.items[0];
const products = [
  { ...productDto, slug: "demo-first", is_active: true, available_qty: available_quantity },
  { ...productDto, id: "00000000-0000-4000-8000-000000000032", slug: "demo-second", available_qty: available_quantity },
];
const config = {
  url: "http://127.0.0.1:54321",
  publishableKey: "sb_publishable_fixture",
  adminEmail: "operator@example.invalid",
  adminPassword: "fixture-password",
  userEmail: "buyer@example.invalid",
  userPassword: "fixture-password",
  expectedStoreIds: store.id,
};

function mockSupabase({ ignoreRevocation = false, extraStore = false, catalog = false, invalidMetric = false } = {}) {
  const issued = new Map();
  const revoked = new Set();
  const issuer = config.url + "/auth/v1";

  async function fetcher(input, options) {
    const url = new URL(input);
    assert.equal(url.origin, config.url);
    assert.equal(options.redirect, "error");

    if (url.pathname === "/auth/v1/token") {
      const admin = JSON.parse(options.body).email === config.adminEmail;
      const id = admin ? adminProfile.id : "00000000-0000-4000-8000-000000000001";
      const session = "00000000-0000-4000-8000-00000000010" + (admin ? "2" : "1");
      const expiresAt = Math.floor(Date.now() / 1000) + 300;
      const claims = { iss: issuer, aud: "authenticated", role: "authenticated", sub: id, session_id: session, exp: expiresAt };
      const token = "fixture." + Buffer.from(JSON.stringify(claims)).toString("base64url") + ".fixture";
      issued.set(token, { id, session, admin });
      return Response.json({ access_token: token, expires_at: expiresAt, user: { id } });
    }
    if (url.pathname === "/auth/v1/logout") {
      assert.equal(url.search, "?scope=local");
      const token = options.headers.Authorization.slice(7);
      if (!ignoreRevocation) revoked.add(issued.get(token).session);
      return new Response(null, { status: 204 });
    }
    const catalogRoute = url.pathname === "/functions/v1/admin-catalog-read-v2";
    assert.ok(catalogRoute ? catalog : url.pathname === "/functions/v1/admin-read-v1");
    const handler = catalogRoute ? handleAdminA2 : handleAdminA1;
    return handler(new Request(input, options), {
      enabled: true,
      issuer,
      cursorKey,
      getUser: async (token) => ({ data: { user: { id: issued.get(token)?.id } } }),
      read: async ({ p_session_id: session, p_operation: operation, p_after_id: afterId }) => {
        if (revoked.has(session)) return { data: { outcome: "auth_required" } };
        if (![...issued.values()].find((item) => item.session === session)?.admin) {
          return { data: { outcome: "forbidden" } };
        }
        const entry = fixture.a1.find((item) => item.operation === operation);
        if (operation === "ADM-STORES") {
          return { data: { outcome: "ready", as_of: entry.as_of, data: { items: extraStore ? [store, store] : [store] } } };
        }
        if (operation === "ADM-CAP" && catalog) {
          const capabilities = [...entry.data.capabilities, "ADM-METRICS-P", "ADM-CATALOG-L"];
          return { data: { outcome: "ready", as_of: entry.as_of, data: { role: "admin", capabilities } } };
        }
        if (operation === "ADM-METRICS-P") {
          return { data: { outcome: "ready", as_of: fixture.a1[0].as_of, data: {
            active_products: { status: "ready", value: invalidMetric ? 0 : 1 },
            low_stock: { status: "unavailable", value: null },
            low_stock_threshold: null,
          } } };
        }
        if (operation === "ADM-CATALOG-L") {
          const anchor = { id: products[0].id, slug: products[0].slug };
          const page = afterId === null
            ? { items: [products[0]], next_anchor: anchor }
            : { items: [products[1]], next_anchor: null };
          return { data: { outcome: "ready", as_of: fixture.a1[0].as_of, data: page } };
        }
        return { data: { outcome: "ready", as_of: entry.as_of, data: entry.data } };
      },
    });
  }

  return { fetcher, revoked };
}

test("smoke driver checks three admin and buyer reads and revokes only the sessions it opened", async () => {
  const mock = mockSupabase();
  const results = await runA1Smoke(config, mock.fetcher);
  assert.deepEqual(results.map((entry) => entry.status), [200, 403, 200, 403, 200, 403, 401]);
  assert.equal(results.at(-1).actor, "revoked_session");
  assert.equal(mock.revoked.size, 2);
});

test("smoke driver refuses production and mismatched hosted demo targets before network use", async () => {
  const never = () => assert.fail("Network must remain unused");
  await assert.rejects(runA1Smoke({
    ...config, url: "https://ayqkjvvlsyblpekmencd.supabase.co", demoRef: "ayqkjvvlsyblpekmencd",
  }, never), /production ditolak/);
  await assert.rejects(runA1Smoke({
    ...config, url: "https://abcdefghijklmnopqrst.supabase.co", demoRef: "bcdefghijklmnopqrstu",
  }, never), /project ref demo/);
});

test("smoke driver rejects extra stores and flags live tokens after signout", async () => {
  const withExtraStore = mockSupabase({ extraStore: true });
  await assert.rejects(runA1Smoke(config, withExtraStore.fetcher), /Daftar toko hasil API berbeda/);
  assert.equal(withExtraStore.revoked.size, 2);

  const withStaleSession = mockSupabase({ ignoreRevocation: true });
  await assert.rejects(runA1Smoke(config, withStaleSession.fetcher), /dicabut tidak menerima 401/);
});

test("combined smoke checks A2 page boundaries, cursor mismatch, buyer denial and revocation on both routes", async () => {
  const mock = mockSupabase({ catalog: true });
  const input = { ...config, catalogProductIds: products.map((item) => item.id).join(","), catalogActiveProducts: 1 };
  const results = await runA1Smoke(input, mock.fetcher);
  assert.deepEqual(results.map((entry) => entry.status), [
    200, 403, 200, 403, 200, 403, 200, 200, 422, 200, 403, 403, 401, 401, 401,
  ]);
  assert.equal(mock.revoked.size, 2);

  const mismatch = mockSupabase({ catalog: true, invalidMetric: true });
  await assert.rejects(runA1Smoke(input, mismatch.fetcher), /Metrik katalog demo tidak sesuai/);
  assert.equal(mismatch.revoked.size, 2);
});
