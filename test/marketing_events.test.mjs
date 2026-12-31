import assert from "node:assert/strict";
import {test} from "node:test";
import {handleVisit} from "../supabase/functions/marketing-events-v1/handler.mjs";

const issuer="http://127.0.0.1:56821/auth/v1";
const actor=crypto.randomUUID();
const sid=crypto.randomUUID();
const product=crypto.randomUUID();

async function visit(body, overrides={}, origin="http://localhost:51987") {
  let input;
  const claims={sub:actor,session_id:sid,iss:issuer,aud:"authenticated",role:"authenticated",
    exp:Math.floor(Date.now()/1000)+300};
  const request=new Request("http://127.0.0.1:56821/functions/v1/marketing-events-v1",{
    method:"POST",body:JSON.stringify(body),
    headers:{origin,authorization:"Bearer fixture."+Buffer.from(JSON.stringify(claims)).toString("base64url")+".fixture"},
  });
  const response=await handleVisit(request,{
    url:"http://kong:8000",issuer,enabled:true,
    getUser:async()=>({data:{user:{id:actor}}}),
    execute:async args=>{
      input=args;
      return {data:{outcome:"ready",as_of:"2026-12-31T00:00:00Z",data:{received:true,extra:"private"}}};
    },...overrides,
  });
  const result=await response.json();
  assert.equal(response.headers.get("cache-control"),"no-store");
  for(const secret of [actor,sid,product,"private"]) assert.ok(!JSON.stringify(result).includes(secret));
  return {input,status:response.status,result};
}

test("only approved event dimensions reach SQL, bound to Auth",async()=>{
  for(const body of [{operation:"CATALOG"},{operation:"DETAIL",product_id:product},{operation:"CART",product_id:product},
    ...["seller-essentials","koleksi-hadiah","bundling-pilihan","saatnya-restock"].map(collection=>({operation:"COLLECTION",collection}))]){
    const {input,status,result}=await visit(body);
    assert.equal(status,200);
    assert.deepEqual(result.data,{received:true});
    assert.deepEqual(input,{p_user_id:actor,p_session_id:sid,p_operation:body.operation,
      p_product:body.product_id??null,p_collection:body.collection??null});
  }
});

test("no client supplied payment, journey, timestamp, identity, query or arbitrary collections",async()=>{
  for(const body of [{operation:"PAID"},{operation:"CATALOG",session_id:sid},{operation:"DETAIL"},
    {operation:"DETAIL",product_id:"invalid"},{operation:"COLLECTION",collection:"produk-unggulan"},
    {operation:"CATALOG",query:"private"},{operation:"CART",product_id:product,at:"today"}]){
    const result=await visit(body);
    assert.equal(result.status,422);
    assert.equal(result.input,undefined);
  }
});

test("disallowed origin, wrong target, invalid session and operator are rejected",async()=>{
  const body={operation:"CATALOG"};
  for(const deps of [{enabled:false},{url:"https://example.org"},{issuer:"https://example.org/auth/v1"}]){
    assert.equal((await visit(body,deps)).status,503);
  }
  assert.equal((await visit(body,{},"https://example.org")).status,503);
  assert.equal((await visit(body,{getUser:async()=>({data:{user:{id:sid}}})})).status,401);
  assert.equal((await visit(body,{execute:async()=>({data:{outcome:"forbidden"}})})).status,403);
});
