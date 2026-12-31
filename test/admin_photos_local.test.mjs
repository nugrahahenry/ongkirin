import test from "node:test";
import assert from "node:assert/strict";
import {randomUUID} from "node:crypto";
import {jpeg} from "../supabase/functions/order-fulfillment-v1/support.mjs";
import {contract,parameters,executePhoto} from "../tool/admin-review/photos/handler.mjs";
import {swatches} from "../tool/admin-review/photos/fixtures.mjs";

const id=randomUUID();
const add={operation:"ADM-PHOTO-ADD",id,expected_revision:"12",idempotency_key:randomUUID(),photo:swatches[0]};

test("photo requests reject malformed JPEGs, oversized uploads and unrelated fields",async()=>{
  const valid=await parameters(add,jpeg);
  assert.match(valid.p_hash,/^[0-9a-f]{64}$/);
  assert.equal(valid.bytes.length,Buffer.from(add.photo,"base64").length);
  for(const changes of [{photo:"text"},{photo:"A".repeat(524292)},{photo:btoa("<svg/>")},
    {photo:add.photo.slice(0,-4)+"AAAA"},{target:randomUUID()},{path:"object"},{price:1},
    {expected_revision:12},{id:"x"},{operation:"ADM-PHOTO-REPLACE"},{order:[id]}]) {
    assert.equal(await parameters({...add,...changes},jpeg),null);
  }
  const {photo,...base}=add;
  for(const order of [[id,id],[id],Array.from({length:9},()=>randomUUID())]) {
    assert.equal(await parameters({...base,operation:"ADM-PHOTO-SORT",order},jpeg),null);
  }
  assert.equal(await parameters({operation:"ADM-PHOTO-L",id,target:null},jpeg),null);
});

test("auth failure and retry never write bytes",async()=>{
  const args=await parameters(add,jpeg);
  for (const outcome of ["forbidden","auth_required","ready","catalog_conflict"]) {
    const value=await executePhoto(args,{rpc:async input=>{
      assert.ok(!("bytes" in input));
      return {data:{outcome}};
    },put:assert.fail,remove:assert.fail});
    assert.equal(value.data.outcome,outcome);
  }
});

test("only known failed commits release the staged object",async()=>{
  for (const uncertain of [false,true]) {
    let stored=null;
    let removed=null;
    const value=await executePhoto(await parameters(add,jpeg),{
      rpc:async args=>!args.p_file?{data:{outcome:"upload"}}:
        uncertain?{error:true}:{data:{outcome:"catalog_conflict"}},
      put:async path=>{stored=path;},
      remove:async path=>{removed=path;},
    });
    assert.ok(value && stored.startsWith(id+"/"));
    assert.equal(removed,uncertain?null:stored);
  }
});

test("DTO does not expose non-gallery URLs or additional properties",()=>{
  const photo=randomUUID();
  const url="http://127.0.0.1:56821/storage/v1/object/public/product-photos/"+id+"/"+photo+".jpg";
  const ctx={parameters:{p_product_id:id}};
  const project=contract(jpeg).projectData;
  const data={revision:"12",result:"ready",product_id:id,items:[{id:photo,url,hidden:true}]};
  assert.deepEqual(project(data,ctx).items,[{id:photo,url}]);
  for(const bad of [url+"?x=1",url.replace(id,randomUUID()),"https://example.invalid/a.jpg"]) {
    assert.equal(project({...data,items:[{id:photo,url:bad}]},ctx),null);
  }
});
