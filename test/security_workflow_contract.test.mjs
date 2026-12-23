import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const workflow = fs.readFileSync(
  new URL('../.github/workflows/security.yml', import.meta.url),
  'utf8',
);

test('security checks run on direct pushes with read-only permissions', () => {
  assert.match(workflow, /push:/);
  assert.match(workflow, /backend\/henry/);
  assert.match(workflow, /workflow_dispatch/);
  assert.match(workflow, /permissions:\s+contents: read/);
  assert.match(workflow, /persist-credentials: false/);
  assert.match(workflow, /actions\/checkout@[0-9a-f]{40}\b/);
  assert.doesNotMatch(workflow, /:\s*(?:write|write-all)\b|\{\{\s*secrets\./);
});

test('security checks validate the index and run offline backend regressions', () => {
  assert.match(workflow, /run: node tool\/check_tracked_secrets\.mjs/);
  assert.match(workflow, /run: node --test test\/\*\.test\.mjs/);
  assert.match(workflow, /run: node --check proxy\/server\.mjs/);
  assert.doesNotMatch(workflow, /continue-on-error:\s*true|\b(?:curl|strix)\b/);
});
