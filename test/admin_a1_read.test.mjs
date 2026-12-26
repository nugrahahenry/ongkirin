import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { handleAdminA1 } from "../supabase/functions/admin-read-v1/handler.mjs";

const fixture = JSON.parse(readFileSync(
  new URL("../supabase/verification/ad05_read_contract_v1.json", import.meta.url),
  "utf8",
));
const subject = fixture.a1.find((entry) => entry.operation === "ADM-PROFILE").data.id;
const session = "00000000-0000-4000-8000-000000000011";
const issuer = "https://demo.example.invalid/auth/v1";
const origin = "https://ongkirin.example.invalid";

function accessToken(overrides = {}) {
  const claims = {
    iss: issuer,
    aud: "authenticated",
    role: "authenticated",
    exp: Math.floor(Date.now() / 1000) + 300,
    sub: subject,
    session_id: session,
    ...overrides,
  };
  return "fixture." + Buffer.from(JSON.stringify(claims)).toString("base64url") + ".fixture";
}

function request({ body = '{"operation":"ADM-CAP"}', token = accessToken(), method = "POST", query = "" } = {}) {
  const headers = { origin, "content-type": "application/json" };
  if (token) headers.authorization = "Bearer " + token;
  return new Request("https://demo.example.invalid/admin-read-v1" + query, {
    method,
    headers,
    body: method === "POST" ? body : undefined,
  });
}

const unexpected = () => assert.fail("Unexpected backend call");
function dependencies(overrides = {}) {
  return {
    enabled: true,
    issuer,
    frontendOrigin: origin,
    getUser: async () => ({ data: { user: { id: subject } }, error: null }),
    read: unexpected,
    ...overrides,
  };
}

test("A1 stays disabled without explicitly enabling the handler", async () => {
  let authCalls = 0;
  const response = await handleAdminA1(request(), dependencies({
    enabled: undefined,
    getUser: async () => { authCalls++; },
  }));
  assert.equal(response.status, 503);
  assert.equal((await response.json()).code, "DATA_UNAVAILABLE");
  assert.equal(authCalls, 0);
});

test("A1 preflight works while disabled and omits CORS for unapproved origins", async () => {
  const allowed = await handleAdminA1(request({ method: "OPTIONS" }), dependencies({ enabled: false, getUser: unexpected }));
  const denied = await handleAdminA1(request({ method: "OPTIONS" }), dependencies({ frontendOrigin: "https://other.example.invalid" }));
  assert.equal(allowed.status, 204);
  assert.equal(await allowed.text(), "");
  assert.equal(allowed.headers.get("Access-Control-Allow-Origin"), origin);
  assert.equal(denied.headers.get("Access-Control-Allow-Origin"), null);
  assert.equal(denied.headers.get("Vary"), "Origin");
});

for (const entry of fixture.a1) {
  test("A1 " + entry.operation + " returns the v1 fixture shape", async () => {
    const token = accessToken();
    const response = await handleAdminA1(request({ body: JSON.stringify({ operation: entry.operation }), token }), dependencies({
      getUser: async (receivedToken) => {
        assert.equal(receivedToken, token);
        return { data: { user: { id: subject, user_metadata: { role: "user" } } } };
      },
      read: async (parameters) => {
        assert.deepEqual(parameters, { p_user_id: subject, p_session_id: session, p_operation: entry.operation });
        return { data: { outcome: "ready", as_of: entry.as_of, data: entry.data } };
      },
    }));
    assert.equal(response.status, 200);
    assert.equal(response.headers.get("Cache-Control"), "no-store");
    assert.deepEqual(await response.json(), entry);
  });
}

test("A1 rejects missing, expired, wrong-project, anonymous and invalid-session tokens", async () => {
  for (const token of [
    null,
    accessToken({ exp: Math.floor(Date.now() / 1000) - 1 }),
    accessToken({ iss: "https://another.example.invalid/auth/v1" }),
    accessToken({ is_anonymous: true }),
    accessToken({ session_id: null }),
  ]) {
    const response = await handleAdminA1(request({ token }), dependencies({ getUser: unexpected }));
    assert.equal(response.status, 401);
    assert.equal((await response.json()).code, "AUTH_REQUIRED");
  }
});

test("A1 rejects an Auth failure or mismatch with the token subject", async () => {
  for (const result of [
    { error: { status: 401, message: "private auth error" } },
    { data: { user: { id: session } } },
  ]) {
    const response = await handleAdminA1(request(), dependencies({ getUser: async () => result }));
    assert.equal(response.status, 401);
    assert.doesNotMatch(await response.text(), /private auth error/);
  }
});

test("A1 rejects target IDs, legacy operations, oversized bodies and query parameters", async () => {
  for (const candidate of [
    { body: JSON.stringify({ operation: "ADM-PROFILE", id: session }) },
    { body: JSON.stringify({ operation: "ADM-ORDER-L" }) },
    { body: '{"operation":"ADM-CAP"}' + " ".repeat(1024) },
    { body: "[" },
    { query: "?scope=all" },
  ]) {
    const response = await handleAdminA1(request(candidate), dependencies());
    assert.equal(response.status, 422);
    assert.equal((await response.json()).code, "INVALID_REQUEST");
  }
});

test("A1 does not return stale privileges from the Auth response", async () => {
  for (const [outcome, status] of [["auth_required", 401], ["forbidden", 403]]) {
    const response = await handleAdminA1(request(), dependencies({
      getUser: async () => ({ data: { user: { id: subject, app_metadata: { role: "admin" } } } }),
      read: async () => ({ data: { outcome, data: { internal: "private" } } }),
    }));
    assert.equal(response.status, status);
    const body = await response.json();
    assert.equal(body.data, null);
    assert.equal(body.code, status === 401 ? "AUTH_REQUIRED" : "OPERATION_NOT_ALLOWED");
    assert.match(body.correlation_id, /^[a-f0-9-]{36}$/);
  }
});

test("A1 sanitizes upstream rate limits, errors and malformed responses", async () => {
  for (const [overrides, status] of [
    [{ getUser: async () => ({ error: { status: 429, message: "private upstream detail" } }) }, 429],
    [{ getUser: async () => ({ error: { status: 500, message: "private upstream detail" } }) }, 503],
    [{ read: async () => ({ status: 429, error: { message: "private upstream detail" } }) }, 429],
    [{ read: async () => ({ error: { code: "42501", message: "private upstream detail" } }) }, 503],
    [{ read: async () => { throw new Error("private upstream detail"); } }, 503],
    [{ read: async () => ({ data: { outcome: "ready", data: {}, as_of: "invalid" } }) }, 503],
  ]) {
    const response = await handleAdminA1(request(), dependencies(overrides));
    assert.equal(response.status, status);
    const body = await response.text();
    assert.doesNotMatch(body, /private upstream detail/);
    assert.equal(JSON.parse(body).data, null);
  }
});
