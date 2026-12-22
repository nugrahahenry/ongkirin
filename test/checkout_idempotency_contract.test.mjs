import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const migration = fs.readFileSync(
  new URL('../supabase/migrations/20261219001800_e3_commit_checkout_v2.sql', import.meta.url),
  'utf8',
);
const foundation = fs.readFileSync(
  new URL('../supabase/migrations/20261219001600_e3_transaction_foundation.sql', import.meta.url),
  'utf8',
);
const wrapper = fs.readFileSync(
  new URL('../supabase/functions/commit-checkout-v2/index.ts', import.meta.url),
  'utf8',
);

test('checkout idempotency is scoped by user and key and returns replay data', () => {
  assert.match(foundation, /primary key\(user_id,idempotency_key\)/);
  assert.match(migration, /where user_id = p_user_id and idempotency_key = p_idempotency_key/);
  assert.match(migration, /'idempotent_replay', true/);
  assert.match(wrapper, /p_idempotency_key: idempotencyKey/);
});

test('same-key replay rejects a different quote instead of creating a second order', () => {
  assert.match(migration, /E3_IDEMPOTENCY_CONFLICT/);
  assert.match(migration, /from public\.e3_checkout_quotes[\s\S]*for update;[\s\S]*select \* into existing_request/);
  assert.match(migration, /E3_QUOTE_USED/);
});
