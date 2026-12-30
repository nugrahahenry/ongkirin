import assert from "node:assert/strict";
import test from "node:test";
import { handleAdminOrders } from "../supabase/functions/admin-orders-read-v1/handler.mjs";
import { importAdminCursorKey } from "../supabase/functions/_shared/admin_cursor.mjs";

const issuer = "http://127.0.0.1:56721/auth/v1";
const cursorKey = await importAdminCursorKey(crypto.randomUUID());
const actor = crypto.randomUUID();
const id = crypto.randomUUID();
const page = { operation: "ADM-ORDER-L", limit: 1 };
const row = {
  id, invoice_number: "ONG-E3-20261230000000123-ABCDEF12", status: "processing",
  payment_status: "paid", fulfillment_review: false, total: 9500, subtotal: 4500, shipping_cost: 5000,
  created_at: "2026-12-30T00:00:00.123456Z", courier_name: "Fixture", courier_service: "Test",
  courier_etd: null, payment_expires_at: null, checkout_version: 2, status_kind: "paid", status_group: "processing",
  recipient_name: "private", user_id: "private", snap_token: "private", raw_response: { internal: "private" },
};

async function send(body, data, deps = {}, sub = actor) {
  const claims = { sub, session_id: crypto.randomUUID(), iss: issuer, aud: "authenticated",
    role: "authenticated", exp: Math.floor(Date.now()/1000)+300 };
  const request = new Request("http://127.0.0.1", {
    method: "POST", body: JSON.stringify(body),
    headers: { authorization: "Bearer fixture." + Buffer.from(JSON.stringify(claims)).toString("base64url") + ".fixture" },
  });
  const response = await handleAdminOrders(request, {
    enabled:true, url:"http://kong:8000", issuer, cursorKey,
    getUser:async () => ({ data:{user:{id:sub}} }),
    read:async () => ({ data:{outcome:"ready", as_of:row.created_at, data} }), ...deps,
  });
  const payload = await response.json();
  assert.equal(response.headers.get("cache-control"), "no-store");
  assert.ok(!JSON.stringify(payload).includes("private"));
  return { status:response.status, data:payload.data };
}

test("A4 restricts target, scope, PII and action fields before RPC", async () => {
  let calls = 0;
  const deps = { read: async () => { calls++; } };
  for (const override of [{enabled:false},{issuer:"https://example.invalid/auth/v1"},
    {url:"https://example.invalid"},{cursorKey:null}]) {
    assert.equal((await send(page,null,{...deps,...override})).status,503);
  }
  for (const body of [{...page,status_group:"unknown"},{...page,limit:51},{...page,limit:null},
    {...page,scope_label:"all"},{...page,user_id:actor},{operation:"ADM-PII",id},
    {operation:"ADM-ORDER-D",id,mark_paid:true},{operation:"ADM-METRICS-O",limit:1}]) {
    assert.equal((await send(body,null,deps)).status,422);
  }
  assert.equal(calls,0);
});

test("A4 cursor binds operator, group, page size and retains microseconds",async () => {
  const first = await send(page,{items:[row],has_more:true});
  assert.equal(first.status,200);
  assert.equal(first.data.items[0].subtotal,undefined);
  const cursor = first.data.next_cursor;
  for (const query of [{...page,limit:2,cursor},{...page,status_group:"review",cursor},
    {...page,cursor:cursor+"a"}]) {
    assert.equal((await send(query,{})).status,422);
  }
  assert.equal((await send({...page,cursor},{},{},crypto.randomUUID())).status,422);
  let parameters;
  await send({...page,cursor},{},{read:async (args)=>{parameters=args;return {data:{outcome:"forbidden"}};}});
  assert.equal(parameters.p_after_created_at,row.created_at);
  assert.equal(parameters.p_after_id,id);
});

test("A4 projects minimal details and rejects mismatched identity, group, scope or review",async () => {
  const query={operation:"ADM-ORDER-D",id};
  const result=await send(query,row);
  assert.equal(result.data.shipping_cost,5000);
  for (const extra of [{id:actor},{checkout_version:1},{total:10},{fulfillment_review:true},
    {status_group:"review"},{invoice_number:"malformed"},{payment_status:"refunded"}]) {
    assert.equal((await send(query,{...row,...extra})).status,503);
  }
});

test("A4 metrics distinguish missing evidence from an exact zero",async () => {
  const metrics={pending_payment:{status:"unavailable",value:null},fulfillment_review:{status:"ready",value:0}};
  const query={operation:"ADM-METRICS-O"};
  assert.deepEqual((await send(query,metrics)).data,metrics);
  assert.equal((await send(query,{...metrics,pending_payment:{status:"ready",value:null}})).status,503);
});
