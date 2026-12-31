import assert from "node:assert/strict";
import {test} from "node:test";
import {handleFulfillment} from "../supabase/functions/order-fulfillment-v1/handler.mjs";

const issuer="http://127.0.0.1:56821/auth/v1";
const actor=crypto.randomUUID();
const sid=crypto.randomUUID();
const target=crypto.randomUUID();

async function send(body, data={}, overrides={}, origin="http://127.0.0.1:5194") {
  let input;
  const claims={sub:actor,session_id:sid,iss:issuer,aud:"authenticated",role:"authenticated",
    exp:Math.floor(Date.now()/1000)+300};
  const request=new Request("http://127.0.0.1:56821/functions/v1/order-fulfillment-v1",{
    method:"POST",body:JSON.stringify(body),
    headers:{origin,authorization:"Bearer fixture."+Buffer.from(JSON.stringify(claims)).toString("base64url")+".fixture"},
  });
  const response=await handleFulfillment(request,{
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

const ship={operation:"ADM-SHIP",order_id:target};
const receive={...ship,operation:"SHOP-RECEIVE"};
const sent={order_id:target,status:"shipped",shipped_at:"2026-12-31T12:00:00.000Z",received_at:null};
const done={...sent,status:"completed",received_at:"2026-12-31T12:10:00.000Z"};

test("fulfillment exposes only status and server timestamps for the requested order",async()=>{
  for (const [op,data,scope] of [
    ["ADM-FULFILLMENT",done,"isolated_demo"],["ADM-SHIP",sent,"isolated_demo"],
    ["ADM-SHIP",done,"isolated_demo"],["SHOP-FULFILLMENT",sent,"own"],["SHOP-RECEIVE",done,"own"],
  ]) {
    const {input,status,result}=await send({...ship,operation:op},data);
    assert.equal(status,200);
    assert.deepEqual(input,{p_session_id:sid,p_user_id:actor,p_order_id:target,p_operation:op});
    assert.deepEqual(result.data,data);
    assert.equal(result.scope_label,scope);
  }
});
test("fulfillment rejects identity, status, payment and receipt overrides before RPC",async()=>{
  for (const body of [{...ship,user_id:actor},{...ship,tracking:"private"},{...ship,status:"completed"},
    {...receive,payment_status:"paid"},{...ship,order_id:"x"},{...ship,operation:"ADM-COMPLETE"}]) {
    const {input,status}=await send(body,sent);
    assert.equal(status,422);
    assert.equal(input,undefined);
  }
});
test("fulfillment fails closed on invalid sessions, wrong scopes and misconfigured projects",async()=>{
  for(const [params,code] of [[{enabled:false},503],[{url:"https://example.invalid"},503],
    [{issuer:"https://example.invalid"},503],[{getUser:async()=>({data:{user:{id:target}}})},401]]){
    const {input,status}=await send(ship,sent,params);
    assert.equal(input,undefined);
    assert.equal(status,code);
  }
  for (const [outcome,code] of [["auth_required",401],["forbidden",403],["not_found",404],["fulfillment_conflict",409]]) {
    assert.equal((await send(ship,sent,{execute:async()=>({data:{outcome}})})).status,code);
  }
});
test("no success for another order, impossible timeline or incomplete transition",async()=>{
  for (const data of [sent,{...done,order_id:actor},{...done,received_at:null},
    {...done,received_at:"2026-12-29T00:00:00Z"},{...done,shipped_at:null}]) {
    assert.equal((await send(receive,data)).status,503);
  }
});
