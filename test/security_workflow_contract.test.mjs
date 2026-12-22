import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const workflow = fs.readFileSync(
  new URL('../.github/workflows/security.yml', import.meta.url),
  'utf8',
);

test('Strix workflow is diff-scoped and has full history', () => {
  assert.match(workflow, /pull_request/);
  assert.match(workflow, /fetch-depth: 0/);
  assert.match(workflow, /--scope-mode diff/);
  assert.match(workflow, /--diff-base/);
  assert.match(workflow, /cancel-in-progress: true/);
  assert.match(workflow, /timeout-minutes: 20/);
});

test('Strix workflow does not fail open on incomplete scans', () => {
  assert.match(workflow, /status.*completed/);
  assert.match(workflow, /Strix run\.json was not produced/);
  assert.match(workflow, /upload-sarif@v3/);
  assert.match(workflow, /secrets\.STRIX_LLM/);
  assert.match(workflow, /secrets\.LLM_API_KEY/);
  assert.doesNotMatch(workflow, /sb_(publishable|secret)_/i);
});
