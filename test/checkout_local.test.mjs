import test from "node:test";
import assert from "node:assert/strict";
import {composeConfig,sandboxProviders,site} from "../tool/admin-local-stack.mjs";
import {checkoutRequest,checkoutRoutes} from "../tool/admin-review/router/sandbox.mjs";
import {shopRequest} from "../tool/admin-review/router/shop.mjs";

const request=(path,origin=site,method="POST")=>new Request("http://edge:9000/"+path,{
  headers:{origin,authorization:"Bearer buyer",cookie:"unrelated","x-forwarded-host":"invalid"},
  method,body:method==="POST"?"{}":null,
});

test("A5 checkout is opt-in and cannot share provider keys with Admin or Flutter",()=>{
  const {services,networks}=composeConfig("local","local");
  assert.equal(services.edge.environment.ONGKIRIN_LOCAL_CHECKOUT,"false");
  assert.deepEqual(services.checkout.profiles,["sandbox"]);
  assert.equal(services.checkout.ports,undefined);
  assert.equal(networks.default.internal,true);
  assert.equal(services.edge.networks,undefined);
  assert.ok(!/MIDTRANS_SERVER_KEY|RAJAONGKIR_API_KEY|proxy\/.env/.test(JSON.stringify(services)));
  const fixture={RAJAONGKIR_API_KEY:"fixture",MIDTRANS_ENVIRONMENT:"sandbox",
    MIDTRANS_SERVER_KEY:["SB","Mid","server","test"].join("-"),SUPABASE_SECRET_KEY:"ignored"};
  assert.deepEqual(Object.keys(sandboxProviders(fixture)),["payment","shipping"]);
  for(const override of [{MIDTRANS_SERVER_KEY:"not-sandbox"},{RAJAONGKIR_API_KEY:" "},{MIDTRANS_ENVIRONMENT:"production"}]){
    assert.throws(()=>sandboxProviders({...fixture,...override}),/konfigurasi/);
  }
});

test("only same-origin checkout v2 requests reach the provider-enabled worker",async()=>{
  let calls=0;
  const send=async(url,{headers,redirect,body})=>{
    calls++;
    assert.equal(headers.get("authorization"),"Bearer buyer");
    assert.equal(headers.has("cookie"),false);
    assert.equal(headers.has("x-forwarded-host"),false);
    assert.equal(redirect,"error");
    assert.ok(url.startsWith("http://checkout:9000/"));
    assert.equal(await new Response(body).text(),"{}");
    return new Response(null,{status:201});
  };
  for(const route of checkoutRoutes){
    for(const [input,enabled,status] of [[request(route),false,404],[request(route,"https://example.invalid"),true,404],
      [request(route,site,"GET"),true,405],[request(route+"?override=1"),true,404],
      [request("midtrans-webhook-v2"),true,404],[request(route),true,201]]){
      assert.equal((await checkoutRequest(input,enabled,send)).status,status);
    }
  }
  assert.equal(calls,4);
});

test("local store lookup excludes the bootstrap origin even with hostile query filters",async()=>{
  const input=request("shop-local/stores?code=eq.A5-LOCAL&code=eq.other&is_demo=eq.false",site,"GET");
  const send=async url=>{
    const query=new URL(url).searchParams;
    assert.deepEqual(query.getAll("code"),["eq.A5-SANDBOX"]);
    assert.equal(query.get("is_demo"),"eq.true");
    assert.equal(query.get("is_active"),"eq.true");
    return new Response("[]");
  };
  assert.equal((await shopRequest(input,send)).status,404);
  assert.equal((await shopRequest(input,send,true)).status,200);
});
