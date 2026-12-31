import assert from "node:assert/strict";
import {test} from "node:test";
import {handleSeller} from "../supabase/functions/seller-applications-v1/handler.mjs";

const issuer="http://127.0.0.1:56821/auth/v1";
const actor=crypto.randomUUID();
const sid=crypto.randomUUID();
const target=crypto.randomUUID();

async function send(body, data={}, overrides={}, origin="http://localhost:51987") {
  let input;
  const claims={sub:actor,session_id:sid,iss:issuer,aud:"authenticated",role:"authenticated",
    exp:Math.floor(Date.now()/1000)+300};
  const request=new Request("http://127.0.0.1:56821/functions/v1/seller-applications-v1",{
    method:"POST",body:JSON.stringify(body),
    headers:{origin,authorization:"Bearer fixture."+Buffer.from(JSON.stringify(claims)).toString("base64url")+".fixture"},
  });
  const response=await handleSeller(request,{
    url:"http://kong:8000",issuer,enabled:true,
    getUser:async()=>({data:{user:{id:actor}}}),
    execute:async args=>{
      input=args;
      return {data:{outcome:"ready",as_of:"2026-12-31T00:00:00Z",data:{...data,extra:"private"}}};
    },...overrides,
  });
  const result=await response.json();
  assert.equal(response.headers.get("cache-control"),"no-store");
  for(const secret of [actor,sid,"private"]) assert.ok(!JSON.stringify(result).includes(secret));
  return {input,status:response.status,result};
}

const apply={operation:"APPLY",confirmed:true,previous_id:null,business:"own_brand",volume:"small"};
const pending={state:"pending",application_id:target,reason:null};
const review={operation:"REVIEW",confirmed:true,application_id:target,decision:"approved",reason:null};

test("seller request identity comes from verified Auth, never the form",async()=>{
  const {input,result,status}=await send(apply,pending);
  assert.equal(status,200);
  assert.deepEqual(result.data,pending);
  assert.equal(input.p_user_id,actor);
  assert.equal(input.p_session_id,sid);
  for(const body of [{...apply,user_id:actor},{...apply,confirmed:1},{...apply,volume:[]},
    {...apply,business:"company"},{...review,decision:"active"},{...review,reason:"private"},
    {...review,decision:"rejected"},{operation:"QUEUE",after:1},{operation:"STATUS",application_id:target}]) {
    const denied=await send(body);
    assert.equal(denied.status,422);
    assert.equal(denied.input,undefined);
  }
});

test("seller queue drops private fields and fails closed on invalid projections",async()=>{
  const body={operation:"QUEUE"};
  const row={business:"handmade",volume:"large",submitted_at:"2026-12-31T10:00:00.000Z",application_id:target};
  const result=await send(body,{items:[{...row,account:actor,email:"private"}],has_more:false});
  assert.deepEqual(result.result.data.items,[row]);
  for(const items of [[null],Array(26).fill(row),[{...row,business:"private"}]]) {
    assert.equal((await send(body,{items,has_more:false})).status,503);
  }
  assert.equal((await send(review,{application_id:crypto.randomUUID(),decision:"approved"})).status,503);
  assert.equal((await send({operation:"STATUS"},{...pending,state:"rejected"})).status,503);
});

test("seller endpoint is local only and rejects invalid principals and stale decisions",async()=>{
  for(const config of [{enabled:false},{url:"https://example.invalid"},{issuer:"https://example.invalid/auth/v1"}]) {
    assert.equal((await send(apply,pending,config)).status,503);
  }
  assert.equal((await send(apply,pending,{},"https://example.invalid")).status,503);
  assert.equal((await send(apply,pending,{getUser:async()=>({data:{user:{id:target}}})})).status,401);
  const conflict=await send(review,{}, {execute:async()=>({data:{outcome:"seller_conflict"}})});
  assert.equal(conflict.status,409);
  assert.equal(conflict.result.code,"SELLER_CONFLICT");
});
