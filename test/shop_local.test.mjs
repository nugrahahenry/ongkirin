import test from "node:test";
import assert from "node:assert/strict";
import {shopRequest} from "../tool/admin-review/router/shop.mjs";

const site="http://127.0.0.1:5194";
function req(path,method="GET",origin=site,body,auth="Bearer fixture") {
  return new Request("http://kong:8000/shop-local/"+path,{method,body,headers:{
    origin,apikey:"never-forward","content-type":"application/json","accept-profile":"private",
    ...(auth?{authorization:auth}:{}),
  }});
}

test("local shop has a narrow method and resource contract",async()=>{
  let calls=0;
  for(const [input,status] of [
    [req("products","GET","https://example.invalid"),404],[req("orders","GET",site,null,null),401],
    [req("rpc/review_seller_v1","POST"),404],[req("rpc/commit_checkout_v2","POST"),404],
    [req("products","PATCH"),405],[req("orders","POST"),405],[req("cart_items","DELETE"),422],
    [req("profiles","PATCH"),422],[req("addresses","POST",site,"x".repeat(17001)),413],
  ]){
    assert.equal((await shopRequest(input,()=>{calls++;})).status,status);
  }
  assert.equal(calls,0);
});

test("relay preserves the user's JWT, query and count but never privileged headers or error details",async()=>{
  const response=await shopRequest(req("products?is_active=eq.true"),async(url,options)=>{
    assert.equal(url,"http://kong:8000/rest/v1/products?is_active=eq.true");
    assert.equal(options.redirect,"error");
    assert.equal(options.headers.get("authorization"),"Bearer fixture");
    assert.equal(options.headers.has("apikey"),false);
    assert.equal(options.headers.has("accept-profile"),false);
    return new Response("[]",{headers:{"content-range":"*/0","set-cookie":"hidden"}});
  });
  assert.equal(response.status,200);
  assert.equal(response.headers.has("set-cookie"),false);
  assert.equal(response.headers.get("content-range"),"*/0");
  const failure=await shopRequest(req("profiles"),async()=>new Response("hidden",{status:403}));
  assert.equal(failure.status,403);
  assert.equal(await failure.text(),"");
});
