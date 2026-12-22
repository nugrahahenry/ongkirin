import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const audit = fs.readFileSync(
  new URL('../supabase/verification/e3_stabilization_audit.sql', import.meta.url),
  'utf8',
);

test('reconciliation audit is read-only and covers idempotency', () => {
  assert.doesNotMatch(audit, /\b(insert|update|delete|alter|drop|truncate|create)\b/i);
  assert.match(audit, /e3_checkout_requests/);
  assert.match(audit, /idempotency_key/);
  assert.match(audit, /e3_payment_events/);
  assert.match(audit, /e3_inventory_reservations/);
});

test('reconciliation audit checks payment replay and stale holds', () => {
  assert.match(audit, /event_hash/);
  assert.match(audit, /processed_at is null/);
  assert.match(audit, /review_after < now\(\)/);
  assert.match(audit, /has_user_lock/);
});
