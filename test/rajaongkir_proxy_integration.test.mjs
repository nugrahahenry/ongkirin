import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { copyFile, mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { pathToFileURL } from 'node:url';
import { shippingSamples, cityBatch } from '../tool/admin-review/shipping.mjs';
import { cityReferences } from '../proxy/city-reference.mjs';

const childProgram = String.raw`
  const timer = globalThis.setTimeout;
  globalThis.setTimeout = (callback, delay, ...args) =>
    timer(callback, delay === 20_000 ? 25 : delay, ...args);
  globalThis.fetch = async (url, { signal, redirect }) => {
    const echo = 'upstream-error-fixture';
    if (redirect !== 'error') throw new Error('Redirect policy missing');
    const search = new URL(url).searchParams.get('search');
    switch (search) {
      case 'city':
        return Response.json({ data: [
          { id: 123, province_name: 'Jawa Barat', city_name: 'Bandung (Kota)', label: echo },
          { id: 124, province_name: 'Jawa Barat', city_name: 'Bandung', subdistrict_name: echo },
        ] });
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

async function startProxy(t, key, timings, cities) {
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
  await copyFile(new URL('../proxy/city-reference.mjs', import.meta.url), join(directory,'city-reference.mjs'));
  child = spawn(process.execPath, ['--input-type=module', '-e', childProgram, pathToFileURL(program).href], {
    env: { PORT: '0', PROXY_HOST: '127.0.0.1', RAJAONGKIR_API_KEY: key,
      ONGKIRIN_REVIEW_TIMING_IPC: timings ? '1' : '0', ONGKIRIN_REVIEW_CITIES_IPC:cities?'1':'0' },
    stdio: ['ignore', 'ignore', 'inherit', 'ipc'],
  });
  const next = () => once(child, 'message', { signal: AbortSignal.timeout(5000) });
  if (timings) assert.deepEqual((await next())[0], {ready:true});
  const [port] = await next();
  if (cities) child.on('message',message=>{ if(message.cities) cities.push(message); });
  return async (search) => {
    const sample = timings ? next() : null;
    const response = await fetch(
      'http://127.0.0.1:' + port + '/api/v1/destination/domestic-destination?search=' + search,
      { signal: AbortSignal.timeout(3000) },
    );
    if (sample) timings.push((await sample)[0]);
    if (cities && !cities.length) await next();
    return response;
  };
}

test('RajaOngkir proxy reports missing configuration without an upstream call', async (t) => {
  const request = await startProxy(t, ' ');
  const response = await request('fixture');
  assert.equal(response.status, 500);
  assert.equal((await response.json()).code, 'RAJAONGKIR_NOT_CONFIGURED');
});

test('A5 proxy emits only the vetted id/code pair over a separate IPC message', async t => {
  const timings = [], cities = [];
  const request = await startProxy(t,'fixture-key',timings,cities);
  const response = await request('city');
  assert.equal(response.status,200);
  assert.equal((await response.json()).data.length,2);
  assert.deepEqual(cities,[{cities:[[123,'3273']]}]);
  assert.deepEqual(Object.keys(timings[0]).sort(),['duration','outcome']);
});

test('city references require a valid provider ID, province and unambiguous jurisdiction', () => {
  const row = {id:'15',province_name:'Jawa Barat',city_name:' KOTA    BANDUNG '};
  assert.deepEqual(cityReferences({data:[
    row, {...row,id:16,city_name:'Kab. Bandung'},
    {id:17,province_name:'dki jakarta',city_name:'Kota Administrasi Jakarta Pusat'},
    {id:18,province_name:'Jawa Timur',city_name:'SURABAYA'},
  ]}), [[15,'3273'],[16,'3204'],[17,'3173'],[18,'3578']]);
  for (const bad of [{city_name:'Bandung'}, {province_name:'Jawa Tengah'}, {city_name:null},
      {id:0},{id:'1.5'},{id:'3e2'}, {id:2147483648}, {id:null,city_id:34},
      {city_name:'Bandung',label:'Kota Bandung'}, {id:true}]) {
    assert.deepEqual(cityReferences({data:[{...row,...bad}]}),[]);
  }
  assert.deepEqual(cityReferences({meta:{code:429},data:[row]}),[]);
  assert.deepEqual(cityReferences({data:Array(1001).fill(row)}),[]);
});

test('private location batch validates input and retains conflicting codes on retry',()=>{
  const attempts=[];
  const batch=cityBatch(statement=>{
    attempts.push(statement);
    if(attempts.length===1) throw new Error('lost acknowledgement');
  });
  for(const bad of [null,[[4,'1234','extra']],[['1','1234']],[[1,'1234;']],[[0,'3171']]]) {
    assert.equal(batch.observe(bad),false);
  }
  assert.ok(batch.observe([[11,'3171'],[11,'3171'],[11,'3273']]));
  batch.flush();
  batch.flush();
  batch.flush();
  assert.equal(attempts.length,2);
  assert.equal(attempts[0],attempts[1]);
  assert.match(attempts[0],/values \(11,'3171'\),\(11,'3273'\)/);
});

test('RajaOngkir proxy preserves successful payloads and sanitizes upstream failures', async (t) => {
  const timings = [];
  const request = await startProxy(t, 'fixture-key', timings);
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
  assert.deepEqual(timings.map(s=>s.outcome), ['ok','error','error','error','error','timeout','timeout']);
  for (const sample of timings) {
    assert.deepEqual(Object.keys(sample).sort(),['duration','outcome']);
    assert.ok(Number.isInteger(sample.duration) && sample.duration >= 0);
  }
});

test('shipping batch rejects extra data and retries the same IDs once after a lost acknowledgement', () => {
  const writes = [];
  const samples = shippingSamples(query => {
    writes.push(query);
    if (writes.length === 1) throw new Error('ack lost');
  });
  for (const bad of [null, {outcome:'ok',duration:0,key:'extra'}, {outcome:'bad',duration:1},
      {outcome:'ok',duration:'5'}, {outcome:'ok',duration:-1}]) {
    assert.equal(samples.observe(bad),false);
  }
  samples.flush();
  assert.equal(writes.length,0);
  assert.equal(samples.observe({outcome:'ok',duration:54}),true);
  samples.flush();
  samples.flush();
  samples.flush();
  assert.equal(writes.length,2);
  assert.equal(writes[0],writes[1]);
  assert.match(writes[0],/'shipping','ok',54\) on conflict \(id\) do nothing/);
});
