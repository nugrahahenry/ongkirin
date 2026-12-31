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

const proof={photo:"/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAMCAgMCAgMDAwMEAwMEBQgFBQQEBQoHBwYIDAoMDAsKCwsNDhIQDQ4RDgsLEBYQERMUFRUVDA8XGBYUGBIUFRT/2wBDAQMEBAUEBQkFBQkUDQsNFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBT/wAARCAAQABADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD8qqKKKAP/2Q==",reason:"damaged",
  description:"Lapisan pelindung barang ternyata sudah rusak saat saya membuka paket"};
test("case actions bind order and revision and omit private fields",async()=>{
  const request={operation:"SHOP-ISSUE",order_id:target,...proof};
  const item={action:"damaged",revision:1,at:done.received_at};
  const support={total:35000,history:[item],reason:"damaged",credited_at:null};
  const data={order_id:target,support:{...support,history:[{...item,actor,notes:"private"}]}};
  const opened=await send(request,data);
  assert.equal(opened.status,200);
  assert.deepEqual(opened.result.data.support,support);
  assert.equal(opened.input.p_user_id,actor);
  for(const extra of [{total:1},{notes:"private"},{action:"approve_refund"},{revision:-1},{revision:0.5},
    {operation:"ADM-SUPPORT",action:"confirm_funds"},{action:"refund"},{user_id:actor}]) {
    assert.equal((await send({...request,...extra},data)).status,422);
  }
  for (const invalid of [{...data,order_id:actor},{...data,support:{...support,total:0}},
    {...data,support:{...support,history:[{...item,revision:4}]}},
    {...data,support:{...support,history:[{...item,action:"approve_refund"}]}}]) {
    assert.equal((await send(request,invalid)).status,503);
  }
  assert.equal((await send({...ship,operation:"SHOP-FULFILLMENT"},{...done,support})).status,200);
});

test("operator case queues reject mismatched tabs and redact identity",async()=>{
  const request={operation:"ADM-CASES",action:"refunds"};
  const row={order_id:target,invoice_number:"ONG-E3-20261231000000000-ABCD12AB",action:"approve_refund",at:done.received_at};
  const data={items:[{...row,phone:"private",actor}],has_more:false};
  const queue=await send(request,data);
  assert.equal(queue.status,200);
  assert.deepEqual(queue.result.data.items,[row]);
  for(const extra of [{action:"toString"},{action:[]},{revision:1},{order_id:"wrong"}]){
    assert.equal((await send({...request,...extra},data)).status,422);
  }
  assert.equal((await send({...request,action:"closed"},data)).status,503);
  assert.equal((await send(request,{...data,has_more:true})).status,503);
});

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
    const {input,status,result}=await send({operation,order_id:target,...(operation==="SHOP-REQUEST"?{...proof,reason:"duplicate"}:{})},{...data,decided_by:actor});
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


test("uploads require a detailed reason, ten words and bounded JPEG without EXIF", async()=>{
  const issue={...proof,operation:"SHOP-ISSUE",order_id:target};
  const exif=Buffer.from(proof.photo,"base64"); exif[3]=0xe1;
  for(const extra of [{reason:"duplicate"},{photo:""},{photo:exif.toString("base64")},{photo:"a".repeat(524289)},
    {description:"satu dua tiga empat lima enam tujuh delapan sembilan"},{description:proof.description+" www.test.com"}]){
    const reply=await send({...issue,...extra});
    assert.equal(reply.status,422);
    assert.equal(reply.input,undefined);
  }
  const data={order_id:target,...proof};
  const read=await send({operation:"ADM-PROOF",order_id:target},{...data,actor});
  assert.deepEqual(read.result.data,data);
  assert.equal((await send({operation:"SHOP-REQUEST",order_id:target})).status,422);
});

test("balance is owner only and debit responses must match order and price",async()=>{
  const body={operation:"SHOP-BALANCE"};
  const data={balance:4500,entries:[{invoice_number:"ONG-E3-20261231000000000-ABCDEF01",amount:4500,at:sent.paid_at,kind:"refund"}]};
  assert.deepEqual((await send(body,{...data,actor})).result.data,data);
  assert.equal((await send({...body,user:actor})).status,422);
  assert.equal((await send(body,{...data,balance:-1})).status,503);
  const debit={operation:"SHOP-PAY-BALANCE",order_id:target,total:4500};
  const paid={order_id:target,total:4500,status:"processing"};
  assert.deepEqual((await send(debit,paid)).result.data,paid);
  for(const extra of [{total:0},{total:4.5},{owner:actor}]) assert.equal((await send({...debit,...extra})).status,422);
  for(const extra of [{total:200},{status:"paid"},{order_id:actor}]) assert.equal((await send(debit,{...paid,...extra})).status,503);
});
