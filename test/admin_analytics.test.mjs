import assert from "node:assert/strict";
import test from "node:test";
import {handleAdminAnalytics} from "../supabase/functions/admin-analytics-v1/handler.mjs";

const issuer = "http://127.0.0.1:56821/auth/v1";
const actor = crypto.randomUUID();
const system = {operation:"ADM-ANALYTICS-SYSTEM", window_days:7};
const marketing = {operation:"ADM-ANALYTICS-MARKETING", window_days:7};
const base = {window_days:7, through_day:"2026-12-31"};
const ops = {...base, critical_skus:0, reserved_skus:0, threshold:5, fulfillment_review:0, paid:2, expired:1,
  shipping_samples:0, shipping_timeouts:0, shipping_p95_ms:null, admin_samples:3, admin_p95_ms:10};
const sales = {...base, checkouts:5, converted:2, paid_orders:2, sales_idr:8000, collections:null,
  retention:null, corridors:null, funnel:null};

async function send(body, data, deps = {}, sub = actor) {
  const claims = { sub, session_id: crypto.randomUUID(), iss: issuer, aud: "authenticated",
    role: "authenticated", exp: Math.floor(Date.now()/1000)+300 };
  const request = new Request("http://127.0.0.1", {
    method: "POST", body: JSON.stringify(body),
    headers: { authorization: "Bearer fixture." + Buffer.from(JSON.stringify(claims)).toString("base64url") + ".fixture" },
  });
  const response = await handleAdminAnalytics(request, {
    enabled:true, url:"http://kong:8000", issuer,
    getUser:async () => ({ data:{user:{id:sub}} }),
    read:async () => ({ data:{outcome:"ready", as_of:"2026-12-31T01:00:00Z", data} }), ...deps,
  });
  const payload = await response.json();
  assert.equal(response.headers.get("cache-control"), "no-store");
  assert.ok(!JSON.stringify(payload).includes("private"));
  return { status:response.status, data:payload.data };
}


test("analytics denies hosted targets, invalid windows, scope changes and extra dimensions before SQL",async()=>{
  let calls=0;
  const read=async()=>{calls++};
  for(const body of [{...system,window_days:1},{...marketing,window_days:"7"},{...system,scope:"all"},
    {...marketing,user_id:actor},{operation:"ADM-ANALYTICS-SYSTEM"},{...system,operation:"ADM-CREATE"}]){
    assert.equal((await send(body,ops,{read})).status,422);
  }
  for(const deps of [{enabled:false},{url:"https://example.org"},{issuer:"https://example.org/auth/v1"}]){
    assert.equal((await send(system,ops,{...deps,read})).status,503);
  }
  assert.equal(calls,0);
});

test("analytics projections preserve zero and omit unapproved fields",async()=>{
  assert.deepEqual((await send(system,{...ops,email:"private",...sales})).data,ops);
  assert.deepEqual((await send(marketing,{...sales,phone:"private",...ops})).data,sales);
  for(const delta of [{admin_samples:-1},{shipping_p95_ms:0},{threshold:null},{shipping_timeouts:1},{window_days:30}]){
    assert.equal((await send(system,{...ops,...delta})).status,503);
  }
});

test("marketing rejects inconsistent or identifiable groups",async()=>{
  const scenario={funnel:[60,41,25,12],collections:[38,17,25,12]};
  assert.deepEqual((await send(marketing,{...sales,scenario:{...scenario,extra:"private"}})).data,{...sales,scenario});
  for(const delta of [{collections:[1,2,3,4]},{funnel:[50,40,20,11]},{funnel:null}]){
    assert.equal((await send(marketing,{...sales,scenario:{...scenario,...delta}})).status,503);
  }
  const measured={...sales,paid_orders:24,collections:[10,11,12,13],retention:[60,30],funnel:[50,40,20,10],
    corridors:[["3171","3273","jne",24]]};
  assert.deepEqual((await send(marketing,measured)).data,measured);
  for(const delta of [{converted:6},{collections:[1,2,3,4]},{retention:[30,31]},{funnel:[30,20,15,12]},
    {corridors:[["private","3273","jne",12]]},{corridors:[["3171","3273","private",12]]}]){
    assert.equal((await send(marketing,{...sales,...delta})).status,503);
  }
});

test("routes and repeat cohorts use identical privacy checks across store and scenario",async()=>{
  const groups={corridors:[["3171","3273","jne",18],["3171","3273","jnt",10]],retention:[20,10]};
  const scenario={funnel:[60,41,25,12],collections:[38,17,25,12],...groups};
  const example={...scenario,order_id:"private",seller_at_purchase:"private"};
  assert.deepEqual((await send(marketing,{...sales,scenario:example})).data,{...sales,scenario});
  assert.equal((await send(marketing,{...sales,...groups,paid_orders:27})).status,503);
  assert.equal((await send(marketing,{...sales,...groups,paid_orders:28})).status,200);
  for (const delta of [
    {retention:[20,11]}, {retention:[20,9]}, {retention:[21,11,"private"]},
    {corridors:groups.corridors.toReversed()}, {corridors:[groups.corridors[0],groups.corridors[0]]},
    {corridors:[["3171","3273","jne",9]]}, {corridors:[["3171","3273","jne",10,"private"]]},
  ]) {
    assert.equal((await send(marketing,{...sales,...delta,paid_orders:50})).status,503);
    assert.equal((await send(marketing,{...sales,scenario:{...scenario,...delta}})).status,503);
  }
});
