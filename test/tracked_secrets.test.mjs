import { execFileSync, spawnSync } from 'node:child_process';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

const checker = fileURLToPath(
  new URL('../tool/check_tracked_secrets.mjs', import.meta.url),
);

function createIndex(t) {
  const cwd = mkdtempSync(join(tmpdir(), 'ongkirin-secret-check-'));
  t.after(() => rmSync(cwd, { recursive: true, force: true }));
  execFileSync('git', ['init', '--quiet'], { cwd });
  return {
    stage(name, contents) {
      writeFileSync(join(cwd, name), contents);
      execFileSync('git', ['add', '--', name], { cwd });
    },
    check() {
      return spawnSync(process.execPath, [checker], { cwd, encoding: 'utf8' });
    },
  };
}

test('allows tracked environment templates with placeholders', (t) => {
  const index = createIndex(t);
  index.stage('.env.example', 'SUPABASE_SECRET_KEY=replace_me\n');
  assert.equal(index.check().status, 0);
});

test('fails on tracked environment files and credentials without printing their values', (t) => {
  const index = createIndex(t);
  const fakeSecret = 'sb_secret_' + 'fictional0123456789abcdef';
  index.stage('.env.local', 'PORT=8787\n');
  index.stage('.env.example', `SUPABASE_SECRET_KEY=${fakeSecret}\n`);
  const result = index.check();
  assert.equal(result.status, 1);
  assert.match(result.stderr, /\.env\.local/);
  assert.match(result.stderr, /\.env\.example/);
  assert.equal((result.stdout + result.stderr).includes(fakeSecret), false);
});

test('fails if the Git index cannot be read', (t) => {
  const cwd = mkdtempSync(join(tmpdir(), 'ongkirin-no-index-'));
  t.after(() => rmSync(cwd, { recursive: true, force: true }));
  const result = spawnSync(process.execPath, [checker], { cwd, encoding: 'utf8' });
  assert.equal(result.status, 1);
  assert.match(result.stderr, /could not read the index/);
});
