import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const workflow = fs.readFileSync(
  new URL('../.github/workflows/security.yml', import.meta.url),
  'utf8',
);

test('Strix workflow is diff-scoped and has full history', () => {
  assert.match(workflow, /push:/);
  assert.match(workflow, /backend\/henry/);
  assert.match(workflow, /workflow_dispatch/);
  assert.match(workflow, /fetch-depth: 0/);
  assert.match(workflow, /--scope-mode diff/);
  assert.match(workflow, /--diff-base/);
  assert.match(workflow, /github\.event\.before/);
  assert.match(workflow, /cancel-in-progress: true/);
  assert.match(workflow, /timeout-minutes: 20/);
  assert.match(workflow, /actions\/checkout@11d5960a326750d5838078e36cf38b85af677262/);
  assert.match(workflow, /upload-sarif@107d1bed955603d0450c957e04541fd3660ec063/);
});

test('Strix workflow does not fail open on incomplete scans', () => {
  assert.match(workflow, /status.*completed/);
  assert.match(workflow, /Strix run\.json was not produced/);
  assert.match(workflow, /upload-sarif@107d1bed955603d0450c957e04541fd3660ec063/);
  assert.match(workflow, /secrets\.STRIX_LLM/);
  assert.match(workflow, /secrets\.LLM_API_KEY/);
  assert.doesNotMatch(workflow, /sb_(publishable|secret)_/i);
});
