import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { copyFile, mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { pathToFileURL } from 'node:url';

const childProgram = String.raw`
  const timer = globalThis.setTimeout;
  globalThis.setTimeout = (callback, delay, ...args) =>
    timer(callback, delay === 20_000 ? 25 : delay, ...args);
  globalThis.fetch = async (url, { signal, redirect }) => {
    const echo = 'upstream-error-fixture';
    if (redirect !== 'error') throw new Error('Redirect policy missing');
    const search = new URL(url).searchParams.get('search');
    switch (search) {
      case 'network':
        throw new Error(echo);
      case 'timeout':
        return new Promise((_, reject) =>
          signal.addEventListener('abort', () => reject(new Error(echo)), { once: true }));
      case 'body-timeout':
        return new Response(new ReadableStream({
          start(controller) {
            signal.addEventListener('abort', () => controller.error(new Error(echo)), { once: true });
          },
        }));
      case 'bad-gateway':
        return Response.json({ message: echo }, { status: 502 });
      case 'quota':
        return Response.json({ message: echo }, { status: 429 });
      case 'rejected':
        return Response.json({ message: echo }, { status: 403 });
      default:
        return Response.json({ data: [{ id: 123 }] });
    }
  };
  console.log = (message) => {
    const port = message.match(/^RajaOngkir proxy aktif di http:\/\/127\.0\.0\.1:(\d+)$/)?.[1];
    if (port) process.send(Number(port));
  };
  await import(process.argv[1]);
`;

async function startProxy(t, key) {
  const directory = await mkdtemp(join(tmpdir(), 'ongkirin-proxy-test-'));
  const program = join(directory, 'server.mjs');
  let child;
  t.after(async () => {
    if (child?.pid && child.exitCode === null && child.signalCode === null) {
      const closed = once(child, 'close');
      child.kill();
      await closed;
    }
    await rm(directory, { recursive: true, force: true });
  });
  await copyFile(new URL('../proxy/server.mjs', import.meta.url), program);
  child = spawn(process.execPath, ['--input-type=module', '-e', childProgram, pathToFileURL(program).href], {
    env: { PORT: '0', PROXY_HOST: '127.0.0.1', RAJAONGKIR_API_KEY: key },
    stdio: ['ignore', 'ignore', 'inherit', 'ipc'],
  });
  const [port] = await once(child, 'message', { signal: AbortSignal.timeout(5000) });
  return (search) => fetch(
    'http://127.0.0.1:' + port + '/api/v1/destination/domestic-destination?search=' + search,
    { signal: AbortSignal.timeout(3000) },
  );
}

test('RajaOngkir proxy reports missing configuration without an upstream call', async (t) => {
  const request = await startProxy(t, ' ');
  const response = await request('fixture');
  assert.equal(response.status, 500);
  assert.equal((await response.json()).code, 'RAJAONGKIR_NOT_CONFIGURED');
});

test('RajaOngkir proxy preserves successful payloads and sanitizes upstream failures', async (t) => {
  const request = await startProxy(t, 'fixture-key');
  const success = await request('fixture');
  assert.equal(success.status, 200);
  assert.deepEqual(await success.json(), { data: [{ id: 123 }] });

  for (const [input, status, code] of [
    ['quota', 429, 'RAJAONGKIR_RATE_LIMITED'],
    ['rejected', 403, 'RAJAONGKIR_UPSTREAM_REJECTED'],
    ['bad-gateway', 502, 'RAJAONGKIR_UPSTREAM_UNAVAILABLE'],
    ['network', 502, 'RAJAONGKIR_UPSTREAM_UNAVAILABLE'],
    ['timeout', 504, 'RAJAONGKIR_UPSTREAM_TIMEOUT'],
    ['body-timeout', 504, 'RAJAONGKIR_UPSTREAM_TIMEOUT'],
  ]) {
    const response = await request(input);
    assert.equal(response.status, status, input);
    const body = await response.json();
    assert.equal(body.code, code, input);
    assert.doesNotMatch(JSON.stringify(body), /upstream-error-fixture|fixture-key/, input);
  }
});
