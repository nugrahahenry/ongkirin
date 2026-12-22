import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const candidate = fs.readFileSync(
  new URL(
    '../supabase/verification/e3_commit_checkout_v2_idempotency_lock.sql',
    import.meta.url,
  ),
  'utf8',
);
const migration = fs.readFileSync(
  new URL(
    '../supabase/migrations/20261222090000_e3_checkout_idempotency_lock.sql',
    import.meta.url,
  ),
  'utf8',
);
const concurrency = fs.readFileSync(
  new URL(
    '../supabase/verification/e3_idempotency_concurrency_test.md',
    import.meta.url,
  ),
  'utf8',
);

test('idempotency candidate locks the owner before the first request lookup', () => {
  assert.match(candidate, /owner_exists boolean/);
  assert.match(candidate, /from public\.profiles[\s\S]*where id = p_user_id[\s\S]*for update/);
  const lockIndex = candidate.indexOf('select true into owner_exists');
  const firstLookupIndex = candidate.indexOf('select * into existing_request');
  assert.ok(lockIndex >= 0 && firstLookupIndex > lockIndex);
  assert.match(migration, /from public\.profiles[\s\S]*for update/);
});

test('idempotency candidate keeps replay and conflict outcomes', () => {
  assert.match(candidate, /E3_IDEMPOTENCY_CONFLICT/);
  assert.match(candidate, /'idempotent_replay', true/);
  assert.match(candidate, /E3_QUOTE_USED/);
  assert.match(concurrency, /E3_IDEMPOTENCY_CONFLICT/);
  assert.match(concurrency, /idempotent_replay: true/);
});
