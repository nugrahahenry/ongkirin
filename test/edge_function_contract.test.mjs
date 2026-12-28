import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const functionSources = new Map(
  [
    'create-checkout-quote-v2',
    'commit-checkout-v2',
    'create-payment-v2',
    'refresh-payment-status-v2',
    'midtrans-webhook-v2',
    'admin-audit-v2',
  ].map((name) => [
    name,
    fs.readFileSync(
      new URL(`../supabase/functions/${name}/index.ts`, import.meta.url),
      'utf8',
    ),
  ]),
);

test('browser-facing v2 functions expose exact-origin CORS', () => {
  for (const name of [
    'create-checkout-quote-v2',
    'commit-checkout-v2',
    'create-payment-v2',
    'refresh-payment-status-v2',
    'admin-audit-v2',
  ]) {
    const source = functionSources.get(name);
    assert.match(source, /Access-Control-Allow-Origin/, name);
    assert.match(source, /Access-Control-Allow-Headers/, name);
    assert.match(source, /Access-Control-Allow-Methods/, name);
    assert.match(source, /request\.method === "OPTIONS"/, name);
  }
  assert.match(functionSources.get('commit-checkout-v2'), /responseBody\(request, 200, data\)/);
});

test('payment refresh exposes retryable provider observations', () => {
  const source = functionSources.get('refresh-payment-status-v2');
  assert.match(source, /\["pending", "deny", "cancel", "failure"\]\.includes\(observedStatus\)/);
  assert.match(source, /provider_status: observedStatus/);
  assert.match(source, /providerResponse\.status === 404/);
  assert.match(source, /providerPayload\.status_code\) === "404"/);
  assert.match(source, /result: "pending"/);
  assert.match(source, /cart_preserved: true/);
});

test('Midtrans webhook returns an empty 204 response for OPTIONS', () => {
  const source = functionSources.get('midtrans-webhook-v2');
  assert.match(source, /if \(status === 204\) \{\s*return new Response\(null, \{ status \}\);/s);
  assert.match(source, /request\.method === "OPTIONS"/);
  assert.match(source, /return reply\(200, \{[\s\S]*received: true/);
});

test('quote provider calls have a bounded timeout and retryable failure response', () => {
  const source = functionSources.get('create-checkout-quote-v2');
  assert.match(source, /AbortController/);
  assert.match(source, /PROVIDER_TIMEOUT_MS = 15_000/);
  assert.match(source, /RAJAONGKIR_UNAVAILABLE/);
  assert.match(source, /RajaOngkir rejected request/);
  assert.match(source, /RajaOngkir request failed/);
  assert.match(source, /PROVIDER_MAX_ATTEMPTS = 3/);
  assert.match(source, /shouldRetryProviderStatus/);
  assert.match(source, /isDailyQuotaExceeded/);
  assert.match(source, /RAJAONGKIR_RATE_LIMITED/);
  assert.match(source, /status === 429/);
  assert.doesNotMatch(source, /status === 400.*invalid api key/);
  assert.match(source, /Accept: "application\/json"/);
});

test('quote provider diagnostics omit upstream message and code', () => {
  const source = functionSources.get('create-checkout-quote-v2');
  assert.match(source, /console\.error\("create-checkout-quote-v2 RajaOngkir rejected request", \{\s*status: rajaResponse\.status,\s*attempts: providerAttempts,\s*daily_quota_exceeded: dailyQuotaExceeded,\s*\}\);/);
  assert.doesNotMatch(source, /providerErrorContext/);
  assert.match(source, /return status === 408 \|\| status === 425 \|\| status >= 500;/);
});
