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
const sent={order_id:target,awb:null,awb_added_at:null,created_at:"2026-12-30T00:00:00.000Z",paid_at:"2026-12-30T01:00:00.000Z",status:"shipped",shipped_at:"2026-12-31T12:00:00.000Z",received_at:null};
const done={...sent,status:"completed",received_at:"2026-12-31T12:10:00.000Z"};

test("cancellation binds operation and payment evidence without returning private fields",async()=>{
  const request={...sent,status:"processing",shipped_at:null,cancellation:"requested",
    requested_at:sent.shipped_at,decided_at:null};
  const approved={...request,status:"cancelled",cancellation:"restocked",decided_at:done.received_at};
  const release={...approved,paid_at:null,requested_at:null,cancellation:"released"};
  for(const [operation,data] of [
    ["ADM-CANCEL",release],["SHOP-CANCEL",release],["SHOP-REQUEST",request],
    ["ADM-APPROVE",approved],["ADM-DECLINE",{...request,cancellation:"declined",decided_at:done.received_at}],
    ["SHOP-FULFILLMENT",{...release,status:"pending",cancellation:"protected",decided_at:null}],
  ]) {
    const {input,status,result}=await send({operation,order_id:target},{...data,decided_by:actor});
    assert.equal(status,200);
    assert.equal(input.p_user_id,actor);
    assert.equal(input.p_operation,operation);
    assert.deepEqual(result.data,data);
  }
  const op={operation:"ADM-APPROVE",order_id:target};
  for(const data of [request,release,{...approved,decided_at:null},{...approved,paid_at:null},
    {...approved,decided_at:sent.created_at},{...approved,shipped_at:sent.shipped_at}]) {
    assert.equal((await send(op,data)).status,503);
  }
  for(const body of [{...op,quantity:1},{...op,refund:true},{...op,awb:"TEST-4405"},
    {...op,operation:"ADM-REFUND"},{...op,operation:"SHOP-APPROVE"}]){
    assert.equal((await send(body,approved)).status,422);
  }
});

test("fulfillment exposes only allowed timeline and waybill data for the requested order",async()=>{
  for (const [op,data,scope] of [
    ["ADM-FULFILLMENT",done,"isolated_demo"],["ADM-SHIP",sent,"isolated_demo"],
    ["ADM-SHIP",done,"isolated_demo"],["SHOP-FULFILLMENT",sent,"own"],["SHOP-RECEIVE",done,"own"],
  ]) {
    const {input,status,result}=await send({...ship,operation:op},data);
    assert.equal(status,200);
    assert.deepEqual(input,{p_session_id:sid,p_user_id:actor,p_order_id:target,p_operation:op,p_awb:null});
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

test("only operators can supply a validated dispatch or subsequent waybill",async()=>{
  for(const operation of ["ADM-SHIP","ADM-RESI"]) {
    const {status,input,result}=await send({...ship,operation,awb:"TEST-0123"},{...sent,awb:"TEST-0123"});
    assert.equal(status,200);
    assert.equal(input.p_awb,result.data.awb);
  }
  for(const body of [{...ship,operation:"ADM-RESI"},{...receive,awb:"TEST-0123"},
    ...["----","X","test","A BCD",null,"A".repeat(41)].map(awb=>({...ship,awb}))]) {
    assert.equal((await send(body,sent)).status,422);
  }
  assert.equal((await send({...ship,awb:"TEST-0123"},sent)).status,503);
  assert.equal((await send(ship,{...sent,paid_at:"2027-01-01Z"})).status,503);
});

test("inbox binds the reader, redacts private fields and checks cursors",async()=>{
  const page={operation:"SHOP-INBOX",unread:true};
  const row={order_id:target,invoice_number:"ONG-E3-20261231000000000-ABCD1234",
    kind:"shipped",at_time:sent.shipped_at,unread:true};
  const {result,input,status}=await send(page,{items:[{...row,awb:"private",actor}],unread_count:1,has_more:false});
  assert.equal(status,200);
  assert.deepEqual(result.data.items,[row]);
  assert.equal(input.p_user_id,actor);
  assert.equal((await send({...page,kind:"shipped"})).status,422);
  assert.equal((await send({...page,user_id:actor})).status,422);
  const mark={operation:"SHOP-READ",order_id:target,kind:"shipped"};
  assert.equal((await send(mark,{marked:true})).status,200);
  assert.equal((await send({...mark,reader:actor})).status,422);
  assert.equal((await send({...mark,kind:"other"})).status,422);
});
