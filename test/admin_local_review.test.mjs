import test from "node:test";
import assert from "node:assert/strict";
import {once} from "node:events";
import {request} from "node:http";
import {join} from "node:path";
import {composeConfig,root,site} from "../tool/admin-local-stack.mjs";
import {reviewServer} from "../tool/admin-review/server.mjs";
import {checkProviderFile,extractSdk,localImages} from "../tool/admin-review/setup.mjs";
import {verifySdk} from "../tool/admin-local-stack.mjs";

test("Only the A5 gateway publishes a port, exclusively on loopback",()=>{
  const {services,networks}=composeConfig("fixture","fixture");
  assert.equal(networks.default.internal,true);
  assert.deepEqual(Object.values(services).flatMap(s=>s.ports??[]),["127.0.0.1:56821:8000"]);
  assert.equal(services.edge.environment.SUPABASE_URL,"http://kong:8000");
  assert.ok(Object.values(services).every(service=>!service.env_file));
  assert.ok(services.edge.volumes.every(mount=>mount.read_only));
});

async function serve(t,session,mode) {
  const server=reviewServer(join(root,"web"),session,mode);
  server.listen(0,"127.0.0.1");
  await once(server,"listening");
  t.after(()=>server.close());
  return (path,method="GET",extra={})=>new Promise((resolve,reject)=>{
    request({hostname:"127.0.0.1",port:server.address().port,path,method,
      headers:{host:new URL(site).host,...extra}},res=>{
      let text="";
      res.setEncoding("utf8");
      res.on("data",s=>text+=s);
      res.on("end",()=>resolve({status:res.statusCode,text,headers:res.headers}));
    }).on("error",reject).end();
  });
}

const endpoint="/__review/session";
const headers={origin:site,"sec-fetch-site":"same-origin","x-ongkirin-review":"1"};

test("First-run prerequisites stay local unless setup is explicitly selected",()=>{
  const images=localImages();
  assert.equal(images.length,6);
  assert.ok(images.includes("supabase/storage-api:v1.112.8"));
  assert.ok(images.every(name=>/^((public\.ecr\.aws|ghcr\.io)\/)?supabase\/[\w-]+:v?[0-9.]+$/.test(name)));
  assert.equal(verifySdk("unknown script"),null);
  assert.throws(()=>extractSdk(Buffer.from("untrusted archive")),/Checksum/);
  const example=join(root,"proxy",".env.template");
  assert.doesNotThrow(()=>checkProviderFile({},example));
  assert.throws(()=>checkProviderFile({sandbox:true},example),/Sandbox/);
  assert.throws(()=>checkProviderFile({proxy:true},example),/RAJAONGKIR_API_KEY/);
});

test("Health distinguishes the local, shipping and Sandbox runners without opening a session",async t=>{
  let count=0;
  for (const mode of ["local","proxy","sandbox"]) {
    const send=await serve(t,async()=>count++,mode);
    const health=await send("/__review/health");
    assert.equal(health.status,200);
    assert.equal(health.headers["x-ongkirin-mode"],mode);
    assert.equal(health.text,"ongkirin-admin-a5");
  }
  assert.equal(count,0);
});

test("Applicant login uses an independent A5 principal behind the same origin guard",async t=>{
  const send=await serve(t,async kind=>kind);
  const path="/__review/applicant";
  assert.equal((await send(path,"POST",{...headers,"sec-fetch-site":"cross-site"})).status,403);
  assert.equal((await send(path,"GET",headers)).status,403);
  assert.equal((await send(path,"POST",headers)).text,"applicant");
  assert.equal((await send(endpoint,"POST",headers)).text,"operator");
});

test("Opening both tabs together only throttles the duplicate login for that role",async t=>{
  const entered=Promise.withResolvers();
  const release=Promise.withResolvers();
  const send=await serve(t,async kind=>{
    if(kind==="operator"){
      entered.resolve();
      await release.promise;
    }
    return kind;
  });
  const login=send(endpoint,"POST",headers);
  await entered.promise;
  try {
    assert.equal((await send("/__review/applicant","POST",headers)).text,"applicant");
    assert.equal((await send(endpoint,"POST",headers)).status,429);
  } finally {
    release.resolve();
  }
  assert.equal((await login).text,"operator");
});

test("Demo login requires the exact A5 origin, host and explicit browser request",async t=>{
  let calls=0;
  const send=await serve(t,async()=>{calls++;return "local-only";});
  for(const h of [{},{...headers,origin:"http://localhost:5194"},{...headers,host:"example.invalid"},
    {...headers,"sec-fetch-site":"cross-site"},{...headers,"x-ongkirin-review":""}]) {
    assert.equal((await send(endpoint,"POST",h)).status,403);
  }
  assert.equal((await send(endpoint,"GET",headers)).status,403);
  assert.equal(calls,0);
  const login=await send(endpoint,"POST",headers);
  assert.equal(login.status,200);
  assert.equal(login.headers["cache-control"],"no-store");
  assert.equal(login.headers["access-control-allow-origin"],undefined);
  assert.equal(calls,1);
});

test("Review server rejects traversal and never leaks Auth errors",async t=>{
  const send=await serve(t,async()=>{throw new Error("sensitive");});
  for (const path of ["/../pubspec.yaml","/%2e%2e/pubspec.yaml","//../.git/config","/%5C..%5Cpubspec.yaml","/%00"]) {
    assert.equal((await send(path)).status,404);
  }
  assert.equal((await send("/")).status,200);
  const response=await send(endpoint,"POST",headers);
  assert.equal(response.status,503);
  assert.equal(response.text,"");
});
