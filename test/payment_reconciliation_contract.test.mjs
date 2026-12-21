import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const migration = fs.readFileSync(
  new URL(
    '../supabase/migrations/20261221002100_e3_retryable_payment_attempts.sql',
    import.meta.url,
  ),
  'utf8',
);
const retryMigration = fs.readFileSync(
  new URL(
    '../supabase/migrations/20261221002200_e3_payment_session_retry.sql',
    import.meta.url,
  ),
  'utf8',
);

test('retryable Midtrans failures stay in the non-terminal reconciliation path', () => {
  assert.match(
    migration,
    /normalized_status not in \(\s*'pending', 'deny', 'cancel', 'failure'/s,
  );
  assert.match(
    migration,
    /Pending and retryable provider observations are recorded for polling/s,
  );
  assert.doesNotMatch(
    migration,
    /is_terminal_event := p_terminal_nonpayable\s+and normalized_status = 'deny'/s,
  );
});

test('only explicit provider expiry can release an inventory reservation', () => {
  assert.match(
    migration,
    /is_terminal_event := p_terminal_nonpayable\s+and normalized_status = 'expire'/s,
  );
  assert.match(migration, /status = 'released'/s);
  assert.match(migration, /status = 'consumed'/s);
});

test('unknown payment sessions acquire a fresh lease for a retry', () => {
  assert.match(retryMigration, /if current_session\.state = 'terminal' then/s);
  assert.match(
    retryMigration,
    /set state = 'creating',[\s\S]*generation = current_session\.generation \+ 1,[\s\S]*lease_until = now\(\) \+ interval '2 minutes'/s,
  );
  assert.match(retryMigration, /next_check_at = null/s);
  assert.match(retryMigration, /'lease_acquired', true/s);
});
