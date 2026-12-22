import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const audit = fs.readFileSync(
  new URL('../supabase/verification/e3_stabilization_audit.sql', import.meta.url),
  'utf8',
);

test('E3 stabilization audit stays read-only and covers idempotency', () => {
  assert.doesNotMatch(audit, /\b(insert|update|delete|alter|drop|truncate|create)\b/i);
  assert.match(audit, /e3_checkout_requests/);
  assert.match(audit, /idempotency_key/);
  assert.match(audit, /count\(distinct quote_id\)/);
  assert.match(audit, /count\(distinct order_id\)/);
});

test('E3 stabilization audit covers reservation and payment replay evidence', () => {
  assert.match(audit, /e3_inventory_reservations/);
  assert.match(audit, /e3_payment_events/);
  assert.match(audit, /event_hash/);
  assert.match(audit, /processed_at is null/);
  assert.match(audit, /review_after < now\(\)/);
});
