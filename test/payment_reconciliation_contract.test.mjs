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
const rotationMigration = fs.readFileSync(
  new URL(
    '../supabase/migrations/20261222054800_e3_payment_transaction_rotation.sql',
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

test('a retry may rotate provider transaction IDs before payment is paid', () => {
  assert.match(
    rotationMigration,
    /current_order\.payment_status = 'paid'[\s\S]*current_session\.provider_transaction_id/s,
  );
  assert.match(
    rotationMigration,
    /current_payment\.status = 'paid'[\s\S]*current_payment\.transaction_id/s,
  );
  assert.match(
    rotationMigration,
    /transaction_id = coalesce\(excluded\.transaction_id, public\.payments\.transaction_id\)/s,
  );
  assert.match(
    rotationMigration,
    /provider_transaction_id = coalesce\(normalized_transaction_id, provider_transaction_id\)/s,
  );
});

test('a previously reviewed capture can be replayed after a verified retry', () => {
  assert.match(rotationMigration, /current_event\.result = 'review_required'/s);
  assert.match(
    rotationMigration,
    /current_event\.observed_status in \('capture', 'settlement'\)/s,
  );
  assert.match(rotationMigration, /normalized_fraud_status = 'accept'/s);
  assert.match(rotationMigration, /else\s+return jsonb_build_object\(\s*'result', 'duplicate'/s);
});
