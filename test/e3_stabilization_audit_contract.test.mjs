import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const audit = fs.readFileSync(
  new URL('../supabase/verification/e3_stabilization_audit.sql', import.meta.url),
  'utf8',
);

test('E3 stabilization audit stays read-only and covers idempotency', () => {
  assert.doesNotMatch(audit, /^\s*(insert|update|delete|alter|drop|truncate|create)\b/im);
  assert.match(audit, /e3_checkout_requests/);
  assert.match(audit, /idempotency_key/);
  assert.match(audit, /count\(distinct quote_id\)/);
  assert.match(audit, /count\(distinct order_id\)/);
  assert.match(audit, /r\.request_hash is distinct from q\.request_hash/);
  assert.match(audit, /from public\.profiles where id = p_user_id for update/);
  assert.match(audit, /between 1 and position\('from public\.e3_checkout_requests' in sql\) - 1/);
});

test('E3 stabilization audit covers reservation and payment replay evidence', () => {
  assert.match(audit, /e3_inventory_reservations/);
  assert.match(audit, /e3_payment_events/);
  assert.match(audit, /event_hash/);
  assert.match(audit, /processed_at is null/);
  assert.match(audit, /review_after < now\(\)/);
  assert.match(audit, /c\.resolution not in \('consumed', 'preserved'\) or r\.active_cart_claim/);
  assert.match(audit, /p\.transaction_id is distinct from s\.provider_transaction_id/);
  assert.match(audit, /e\.result = 'applied'/);
  assert.match(audit, /when e\.observed_status = 'expire'\s+then o\.payment_status not in \('expired', 'paid', 'refunded'\)/);
  assert.match(audit, /order by e0\.received_at desc, e0\.id desc/);
});
