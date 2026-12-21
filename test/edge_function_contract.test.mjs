import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const commitSource = fs.readFileSync(
  new URL('../supabase/functions/commit-checkout-v2/index.ts', import.meta.url),
  'utf8',
);

test('commit checkout v2 exposes exact-origin CORS for browser requests', () => {
  assert.match(commitSource, /Access-Control-Allow-Origin/);
  assert.match(commitSource, /Access-Control-Allow-Headers/);
  assert.match(commitSource, /Access-Control-Allow-Methods/);
  assert.match(commitSource, /request\.method === "OPTIONS"/);
  assert.match(commitSource, /responseBody\(request, 200, data\)/);
});
