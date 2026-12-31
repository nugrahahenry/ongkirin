import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { importReferences } from '../tool/admin-review/import-commerce.mjs';
import { cityReferences } from '../proxy/city-reference.mjs';

const account = {
  account:crypto.randomUUID(),
  effective_at:'2026-12-01T00:00:00Z',
  classification:'seller',
};
const city={location_id:123,city_code:'3173'};

test('A5 import defaults to rollback and sends constrained values only in COPY rows', () => {
  let sent;
  const data={accounts:[account],cities:[city]};
  const result=importReferences(data,{write:query=>{sent=query;}});
  assert.deepEqual(result,{applied:false,accounts:1,cities:1});
  assert.ok(sent.includes('\\copy pg_temp.decisions from stdin'));
  assert.ok(sent.includes('\\copy pg_temp.locations from stdin'));
  assert.equal(sent.split(account.account).length,2);
  assert.ok(sent.trimEnd().endsWith('rollback;'));
  assert.deepEqual(importReferences({accounts:[{...account,classification:'consumer'}]},{
    apply:true,write:query=>{sent=query;},
  }),{applied:true,accounts:1,cities:0});
  assert.ok(sent.includes('\tfalse\n'));
  assert.ok(sent.trimEnd().endsWith('commit;'));
});

test('A5 importer rejects identifiers, role escalation, invalid dates and unapproved data before SQL',()=>{
  let calls=0;
  const write=()=>{calls++;};
  for (const delta of [
    {account:'invalid'}, {account:account.account+'\n'}, {role:'admin'}, {classification:'admin'},
    {effective_at:'2026-02-30T00:00:00Z'}, {effective_at:'2026-12-01'}, {phone:'private'},
  ]) {
    assert.throws(()=>importReferences({accounts:[{...account,...delta}]},{write}),/tidak valid/);
  }
  for(const delta of [{location_id:'123'},{location_id:-1},{city_code:'3173\n'},{city_code:3173},{address:'private'}]){
    assert.throws(()=>importReferences({cities:[{...city,...delta}]},{write}),/tidak valid/);
  }
  for(const bad of [null, {},{cities:[]},{cities:[city],apply:true},{accounts:Array(5001).fill(account)}]){
    assert.throws(()=>importReferences(bad,{write}),/tidak valid/);
  }
  assert.equal(calls,0);
});

test('every BPS city reported by the A5 proxy has a Flutter label and round-trips unambiguously',()=>{
  const dart=readFileSync(new URL('../lib/features/admin/presentation/admin_analytics_view.dart',import.meta.url),'utf8');
  const provinces={'31':'DKI Jakarta','32':'Jawa Barat','33':'Jawa Tengah','34':'DI Yogyakarta',
    '35':'Jawa Timur','36':'Banten'};
  const labels=[...dart.matchAll(/'(\d{4})' => '([^']+)'/g)];
  assert.equal(labels.length,35);
  for(const [,code,name] of labels) {
    const city_name=Number(code.slice(2))>=71?'Kota '+name:name;
    assert.deepEqual(cityReferences({data:[{id:987,city_name,province_name:provinces[code.slice(0,2)]}]}),
      [[987,code]],name);
  }
});
