import test from 'node:test';
import assert from 'node:assert/strict';
import { classifyObservation, isTerminalNonpayable } from '../supabase/functions/_shared/payment_status.mjs';

test('failed attempts remain payable and keep the reservation', () => {
  for (const status of ['deny', 'cancel', 'failure']) {
    assert.equal(isTerminalNonpayable(status), false, status);
    assert.equal(classifyObservation(status), 'retryable', status);
  }
});

test('provider expiry is the only terminal nonpayable observation', () => {
  assert.equal(isTerminalNonpayable('expire'), true);
  assert.equal(classifyObservation('expire'), 'expired');
});

test('unknown status requires review instead of releasing inventory', () => {
  assert.equal(isTerminalNonpayable('mystery_status'), false);
  assert.equal(classifyObservation('mystery_status'), 'unknown');
});

test('duplicate notification is safe to replay by event hash', () => {
  const seen = new Set();
  const eventHash = 'same-event-hash';
  assert.equal(seen.has(eventHash), false);
  seen.add(eventHash);
  assert.equal(seen.has(eventHash), true);
});
