import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const source = fs.readFileSync(
  new URL('../supabase/functions/admin-audit-v2/index.ts', import.meta.url),
  'utf8',
);

test('admin audit requires an authenticated admin role', () => {
  assert.match(source, /auth\.getUser\(accessToken\)/);
  assert.match(source, /from\("profiles"\)/);
  assert.match(source, /asString\(profile\?\.role\) !== "admin"/);
  assert.match(source, /ADMIN_REQUIRED/);
});

test('admin audit is read-only and returns aggregate integrity evidence', () => {
  assert.doesNotMatch(source, /\.insert\(|\.update\(|\.delete\(|\.rpc\(/);
  assert.match(source, /reservation_mismatches/);
  assert.match(source, /paid_session_mismatches/);
  assert.match(source, /active_cart_claims/);
  assert.match(source, /cart_claim_resolution_mismatches/);
  assert.doesNotMatch(source, /recipient_name|recipient_phone|shipping_address/);
});
