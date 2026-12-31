import assert from 'node:assert/strict';
import test from 'node:test';
import {candidate} from '../tool/hosted-release.mjs';
import {acceptsDemo, hostedDemo, operationsPrefix} from '../supabase/functions/_shared/admin_read.mjs';
import {handleVisit} from '../supabase/functions/marketing-events-v1/handler.mjs';
import {handleAdminStock} from '../supabase/functions/admin-stock-v1/handler.mjs';

const ref='a'.repeat(20);
const url='https://'+ref+'.supabase.co';
const issuer=url+'/auth/v1';
const origin='https://shop.example.org';
const env=(overrides={})=>new Map(Object.entries({
  ONGKIRIN_HOSTED_DEMO_REF:ref, ONGKIRIN_HOSTED_DEMO_ENABLED:'true',
  ONGKIRIN_APP_ORIGIN:origin, ...overrides,
}));
const hosted=hostedDemo(env(),url,issuer);
const deps={hosted,url,issuer,enabled:true,frontendOrigin:origin};
const request=from=>new Request(url,{method:'POST',headers:from?{origin:from}:{}});

test('online routes require explicit opt-in, exact service, issuer and HTTPS web origin',()=>{
  assert.ok(acceptsDemo(request(origin),deps));
  for(const from of [null,'null','http://shop.example.org',origin+'.attacker.example'])
    assert.equal(acceptsDemo(request(from),deps),false);
  for(const host of ['*','https://*.example.org','http://app.example.org','https://localhost',
    'https://app.local','https://127.0.0.1','https://a@shop.example.org',origin+'/',origin+'?page',url])
    assert.equal(hostedDemo(env({ONGKIRIN_APP_ORIGIN:host}),url,issuer),null);
  assert.equal(hostedDemo(env({ONGKIRIN_HOSTED_DEMO_ENABLED:'false'}),url,issuer),null);
  assert.equal(hostedDemo(env(),url+'.example.org',issuer),null);
  assert.equal(hostedDemo(env(),url,issuer+'/'),null);
  assert.equal(hostedDemo(env({ONGKIRIN_HOSTED_DEMO_REF:'b'.repeat(20)}),url,issuer),null);
  assert.equal(operationsPrefix(env(),hosted,url),'ongkirin_');
  assert.equal(operationsPrefix(env({ONGKIRIN_REHEARSE_OPS:'true'}),null,url),'review_');
});

test('hosted gates precede Auth, scope and RPC checks',async()=>{
  for(const handler of [handleVisit,handleAdminStock]){
    for(const [from,settings,status] of [[origin,deps,401],['https://wrong.example.org',deps,503],
      [null,deps,503],[origin,{...deps,enabled:false},503],[origin,{...deps,hosted:null},503]]){
      const response=await handler(request(from),settings);
      assert.equal(response.status,status);
      assert.equal(response.headers.get('cache-control'),'no-store');
      if(from!==origin)assert.equal(response.headers.get('access-control-allow-origin'),null);
    }
  }
});

test('candidate is pinned, one-shot, free of fixtures and closed to all testers by default',()=>{
  const sql=candidate();
  assert.equal(sql,candidate());
  assert.doesNotMatch(sql,/^\s*(commit|rollback);|public\.review_|scenario_report|ongkirin_fulfillment_v1|insert into auth\.|insert into ongkirin_ops\.participants/im);
  assert.match(sql,/Unexpected baseline/);
  assert.match(sql,/Unexpected public RPC access/);
  assert.match(sql,/Unexpected private table or schema access/);
  assert.match(sql,/join ongkirin_ops\.participants tester on tester\.user_id=o\.user_id/);
  assert.equal(sql.match(/from ongkirin_ops\.participants where user_id=p_user_id/g)?.length,3);
});
