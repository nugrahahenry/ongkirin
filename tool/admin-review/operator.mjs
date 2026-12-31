import {randomUUID} from "node:crypto";
import {readFileSync} from "node:fs";
import {setTimeout as sleep} from "node:timers/promises";
import {api,site,sql,run} from "../admin-local-stack.mjs";
import {smokeSeller} from "./seller-smoke.mjs";
import {smokeShop} from "./shop-smoke.mjs";
import {buildEditorialSeed} from "./editorial-catalog.mjs";
import {smokeGallery} from "./photos/smoke.mjs";

const capabilities = [
  "ADM-CAP","ADM-STORES","ADM-PROFILE","ADM-METRICS-P","ADM-CATALOG-L",
  "ADM-STOCK","ADM-CREATE","ADM-EDIT","ADM-ACTIVE","ADM-METRICS-O","ADM-ORDER-L","ADM-ORDER-D",
  "ADM-ANALYTICS-SYSTEM","ADM-ANALYTICS-MARKETING",
];

async function submit(path,key,body,token) {
  return fetch(api+path,{
    method:"POST",redirect:"error",signal:AbortSignal.timeout(12000),
    headers:{"content-type":"application/json",apikey:key,origin:site,
      ...(token?{authorization:"Bearer "+token}:{})},
    body:JSON.stringify(body),
  });
}

async function register(key) {
  const login={email:"a5-"+randomUUID()+"@example.invalid",password:randomUUID()+"aA1!"};
  const res=await submit("/auth/v1/signup",key,login);
  if(!res.ok) throw new Error("Auth fixture A5 HTTP "+res.status);
  const session=await res.json();
  if(!session.user?.id || !session.access_token) throw new Error("Auth fixture belum aktif");
  return {id:session.user.id,login,token:session.access_token};
}

async function check(key,token,route,operation,args={},status=200) {
  const res=await submit("/functions/v1/admin-"+route,key,{operation,...args},token);
  if(res.status!==status) throw new Error(operation+" HTTP "+res.status+" (ekspektasi "+status+")");
  if(status!==200) return;
  const {data}=await res.json();
  if(!data) throw new Error("DTO tidak tersedia: "+operation);
  return data;
}

async function seed(key) {
  const count=sql("select count(*) from ongkirin_admin.demo_order_cohort where fixture_run='00000000-0000-4000-8000-0000000000a5';","Cek fixture");
  if(count==="5") return;
  if(count!=="0") throw new Error("Cohort pesanan A5 tidak sesuai");
  const buyer=await register(key);
  const second=await register(key);
  sql(readFileSync(new URL("./fixtures.sql",import.meta.url),"utf8"),"Fixture A5",{buyer:buyer.id,second:second.id});
}

async function smokeVisits(key, actor, token) {
  const path="/functions/v1/marketing-events-v1";
  const checkVisit=async(body,expected,bearer=token)=>{
    const response=await submit(path,key,body,bearer);
    if(response.status!==expected) throw new Error("Kunjungan A5 HTTP "+response.status+" (ekspektasi "+expected+")");
    if(expected===200 && JSON.stringify((await response.json()).data)!=='{"received":true}') {
      throw new Error("Respons event tidak valid");
    }
  };
  const catalog={operation:"CATALOG"};
  const collection={operation:"COLLECTION",collection:"seller-essentials"};
  await checkVisit(catalog,401,null);
  await checkVisit({...collection,email:"extra"},422);
  await checkVisit({operation:"PAID"},422);
  await Promise.all([checkVisit(catalog,200),checkVisit(catalog,200)]);
  await checkVisit(collection,200);
  await checkVisit(collection,200);
  const product=sql("select id from public.products where is_active and is_demo order by id limit 1;","SKU lokal");
  const windows=process.platform==="win32";
  const args=["--packages=.dart_tool/package_config.json","tool/admin-review/visit_probe.dart"];
  run(windows?"cmd.exe":"dart",windows?["/d","/c","dart.bat",...args]:args,
    "Probe Dart ke Edge A5",{input:JSON.stringify({token,product}),timeout:30000});
  // Remove only this fresh smoke session's visits before linking the operator.
  const counts=sql(`with removed as (
    delete from review_local.visits v using review_local.visit_keys k,auth.sessions s
    where v.id=k.visit and s.id=k.session_id and s.user_id=:'actor'
    returning v.catalog,v.detail,v.added,v.collections)
    select count(*)=1 and bool_and(catalog and detail and not added and cardinality(collections)=4) from removed;`,
    "Dedup sesi A5",actor);
  if(counts!=="t") throw new Error("Duplikasi kunjungan");
  return expected=>checkVisit(catalog,expected);
}

async function smoke(key,token) {
  const read=(...args)=>check(key,token,...args);
  const caps=await read("read-v1","ADM-CAP");
  if(!capabilities.every(c=>caps.capabilities.includes(c))) throw new Error("Capability A5 belum lengkap");
  const profile=await read("read-v1","ADM-PROFILE");
  const stores=await read("read-v1","ADM-STORES");
  const products=await read("catalog-read-v2","ADM-METRICS-P");
  const catalog=await read("catalog-read-v2","ADM-CATALOG-L");
  if(profile.role!=="admin" || !stores.items.length || !catalog.items.length ||
    products.low_stock.status!=="ready") throw new Error("A1/A2 belum lengkap");
  const id=catalog.items.find(item=>item.is_bundle===false)?.id;
  if(!id) throw new Error("Produk satuan untuk pemeriksaan A3 tidak tersedia");
  await read("stock-v1","ADM-STOCK-GET",{id});
  await read("catalog-write-v1","ADM-CREATE-GET");
  await read("catalog-write-v1","ADM-EDIT-GET",{id});
  await read("catalog-write-v1","ADM-ACTIVE-GET",{id});
  const metrics=await read("orders-read-v1","ADM-METRICS-O");
  const orders=await read("orders-read-v1","ADM-ORDER-L",{limit:10});
  const kinds=new Set(orders.items.map(item=>item.status_kind));
  if(metrics.pending_payment.value<1 || metrics.fulfillment_review.value<1 ||
    (orders.items.length===5 && !["pending","review","paid","expired","completed"].every(s=>kinds.has(s)))) {
    throw new Error("Status pesanan demo tidak sesuai");
  }
  const detail=await read("orders-read-v1","ADM-ORDER-D",{id:orders.items[0].id});
  if(/recipient|shipping_address|phone|user_id|transaction_id|snap_token|raw_response/i.test(
    JSON.stringify([orders,detail]))) throw new Error("Periksa redaksi pesanan");
  console.log("PASS A1–A4: 12 operasi baca/form, 5 status pesanan, tanpa kontak pembeli.");
  for (const window_days of [7,30,90]) {
    const system=await read("analytics-v1","ADM-ANALYTICS-SYSTEM",{window_days});
    const marketing=await read("analytics-v1","ADM-ANALYTICS-MARKETING",{window_days});
    if(system.fulfillment_review!==metrics.fulfillment_review.value ||
       system.critical_skus!==products.low_stock.value || marketing.paid_orders!==system.paid ||
       marketing.converted>marketing.checkouts || marketing.scenario?.funnel?.length!==4 ||
       marketing.scenario?.collections?.length!==4 || system.window_days!==window_days ||
       system.admin_p95_ms==null) throw new Error("Agregat analitik tidak konsisten");
    const {corridors,retention}=marketing.scenario;
    if (JSON.stringify(retention)!=="[40,16]" || JSON.stringify(corridors)!==
        '[["3171","3273","jne",22],["3171","3273","jnt",16],["3171","3275","sicepat",13],["3171","3578","jne",10]]' ||
        (marketing.paid_orders<10 && marketing.corridors!==null) ||
        /user_id|order_id|seller_at_purchase|restock_categories|recipient|address|transaction_id/i.test(JSON.stringify(marketing)))
      throw new Error("Agregat kota atau retensi tidak sesuai");
  }
  console.log("PASS 4 rute/kurir, 16 dari 40 penjual, isolasi skenario dan redaksi data.");
  await check(key,token,"analytics-v1","ADM-ANALYTICS-SYSTEM",{window_days:8},422);
  console.log("PASS analitik 7/30/90 hari, konsistensi A2/A4 dan pengukuran latensi.");
}

export async function prepareOperator(key,photos=false) {
  for(let i=0;i<30;i++) {
    const ready=await fetch(api+"/auth/v1/health",{redirect:"error",signal:AbortSignal.timeout(1500)})
      .then(r=>r.ok,()=>false);
    if(ready) break;
    if(i===29) throw new Error("Gateway belum siap");
    await sleep(500);
  }
  for (const route of ["/auth/v1/token?grant_type=refresh_token","/functions/v1/admin-read-v1"]) {
    const headers=["apikey","authorization","content-type","x-client-info"];
    if (route.startsWith("/auth")) headers.push("x-supabase-api-version");
    const res=await fetch(api+route,{
      method:"OPTIONS", redirect:"error",signal:AbortSignal.timeout(12000),
      headers:{origin:site,"access-control-request-method":"POST","access-control-request-headers":headers.join(",")},
    });
    const allowed=res.headers.get("access-control-allow-headers")?.toLowerCase().split(/,\s*/);
    if(!res.ok || res.headers.get("access-control-allow-origin")!==site || !headers.every(h=>allowed?.includes(h))) {
      throw new Error("Preflight browser gagal: "+route);
    }
  }
  await seed(key);
  // Normalize only the original A5 fixture labels. Never rewrite order snapshots,
  // user-created products, quantities or payment data.
  sql(`begin;
    delete from ongkirin_admin.timings where observed_at < now()-interval '90 days';
    update public.products p set sku='OKR-'||substring(p.sku from 6)
    where p.is_demo and p.sku ~ '^DEMO-(BM|BW|LK|PT|KD|LB)$'
      and p.slug=lower(p.sku)
      and not exists(select from public.products other where other.sku='OKR-'||substring(p.sku from 6));
    with depot as (
      update public.stores s set name='Gudang Ongkirin',district='Zona 01',
        city='Area distribusi',province='Wilayah pusat',address_line='Pusat pengiriman'
      from ongkirin_admin.approved_demo_stores a
      where s.id=a.store_id and s.is_demo and s.code='A5-LOCAL' and s.name='Gudang Demo Ongkirin'
        and s.address_line='Lokasi simulasi lokal' and a.approved_address_line=s.address_line
      returning s.id,s.address_line
    ) update ongkirin_admin.approved_demo_stores a set approved_address_line=d.address_line
      from depot d where a.store_id=d.id;
    insert into review_local.store_scope(store_id)
      select s.id from public.stores s join ongkirin_admin.approved_demo_stores a on a.store_id=s.id
      where s.code='A5-LOCAL' and s.is_demo and s.is_active and s.address_line=a.approved_address_line
      on conflict do nothing;
    commit;`,"Label katalog A5");
  sql(buildEditorialSeed(),"Katalog editorial A5");
  // The runner owns the entire dedicated Compose project. Revoke the previous
  // process's operator as well if the machine shut down without a clean exit.
  sql(`begin;
    create table if not exists review_local.operator (id uuid primary key references auth.users(id));
    delete from ongkirin_admin.operator_capabilities where operator_id in (select id from review_local.operator);
    update public.profiles set role='user' where id in (select id from review_local.operator);
    delete from auth.sessions where user_id in (select id from review_local.operator);
    delete from review_local.operator;
    commit;`, "Cabut sesi review sebelumnya");
  const admin=await register(key);
  const applicant=await register(key);
  const actor={actor:admin.id,applicant:applicant.id};
  const revoke=()=>sql(`begin;
    delete from ongkirin_admin.operator_capabilities where operator_id=:'actor';
    update public.profiles set role='user' where id=:'actor';
    delete from auth.sessions where user_id in (:'actor',:'applicant');
    delete from review_local.operator where id=:'actor';
    commit;`,"Cabut akses operator A5",actor);
  try {
    await check(key,null,"read-v1","ADM-CAP",{},401);
    await check(key,admin.token,"read-v1","ADM-CAP",{},403);
    await check(key,admin.token,"analytics-v1","ADM-ANALYTICS-SYSTEM",{window_days:7},403);
    const checkVisit=await smokeVisits(key,actor,admin.token);
    sql(`begin;
      insert into review_local.operator values (:'actor');
      update public.profiles set role='admin', full_name='Operator Ongkirin' where id=:'actor';
      insert into ongkirin_admin.operator_capabilities(operator_id,operation)
        select :'actor',unnest(array['${capabilities.join("','")}']);
      commit;`,"Operator A5",actor);
    await checkVisit(403);
    const buyer=await register(key);
    const checkFulfillment=async(token,operation,expected)=>{
      const response=await submit("/functions/v1/order-fulfillment-v1",key,{operation,order_id:randomUUID()},token);
      if(response.status!==expected) throw new Error(operation+" HTTP "+response.status+" (ekspektasi "+expected+")");
      await response.body?.cancel();
    };
    await checkFulfillment(null,"ADM-SHIP",401);
    await checkFulfillment(buyer.token,"ADM-SHIP",403);
    await checkFulfillment(admin.token,"ADM-SHIP",403);
    await checkFulfillment(admin.token,"ADM-APPROVE",403);
    sql("insert into review_local.shipping_operators values(:'actor');","Operator pengiriman A5",actor);
    const checkQueue=async(token,expected,action="complaints")=>{
      const res=await submit("/functions/v1/order-fulfillment-v1",key,{operation:"ADM-CASES",action},token);
      const result=await res.json();
      if(res.status!==expected || (expected===200 && (!Array.isArray(result.data?.items) ||
        /actor|address|transaction_id|user_id|raw_response|token|phone/i.test(JSON.stringify(result.data))))) {
        throw new Error("Antrean purnajual HTTP "+res.status+" (ekspektasi "+expected+")");
      }
    };
    await checkQueue(null,401);
    await checkQueue(buyer.token,403);
    await checkQueue(admin.token,403);
    sql("insert into review_local.support_operators values(:'actor');","Akses purnajual A5",actor);
    for(const action of ["complaints","refunds","closed"]) await checkQueue(admin.token,200,action);
    sql(readFileSync(new URL("./support-scenario.sql",import.meta.url),"utf8"),"Komplain dan refund A5");
    console.log("PASS antrean, komplain, riwayat refund, isolasi dan replay (rollback).");
    await checkFulfillment(admin.token,"ADM-SHIP",404);
    await checkFulfillment(buyer.token,"SHOP-RECEIVE",404);
    await checkFulfillment(buyer.token,"ADM-APPROVE",403);
    await checkFulfillment(admin.token,"SHOP-CANCEL",403);
    await checkFulfillment(admin.token,"ADM-CANCEL",404);
    await checkFulfillment(buyer.token,"SHOP-REQUEST",422);
    for(const [token,status] of [[buyer.token,200],[admin.token,403],[null,401]]) {
      const res=await submit("/functions/v1/order-fulfillment-v1",key,{operation:"SHOP-BALANCE"},token);
      const body=await res.json();
      if (res.status!==status || (status===200 && (!Number.isSafeInteger(body.data?.balance) ||
          !Array.isArray(body.data.entries)))) throw new Error("Saldo A5 HTTP "+res.status+" (ekspektasi "+status+")");
    }
    console.log("PASS saldo belanja, akses pemilik, penolakan admin dan anonim.");
    await checkFulfillment(buyer.token,"SHOP-CANCEL",404);
    sql(readFileSync(new URL("./cancellation-scenario.sql",import.meta.url),"utf8"),
      "Pembatalan dan stok A5");
    console.log("PASS pembatalan, batas pembayaran, keputusan Admin dan pemulihan stok satu kali (rollback).");
    sql(readFileSync(new URL("./fulfillment-scenario.sql",import.meta.url),"utf8"),
      "Pengiriman dan konfirmasi penerimaan A5");
    for (const [user,operation,status] of [[buyer,"SHOP-INBOX",200],[buyer,"ADM-INBOX",403],[admin,"ADM-INBOX",200]]) {
      const res=await submit("/functions/v1/order-fulfillment-v1",key,{operation,unread:false},user.token);
      const body=await res.json();
      if (res.status!==status || (status===200 && (!Array.isArray(body.data?.items) ||
          /"awb"|user_id|address|recipient|phone|transaction_id/i.test(JSON.stringify(body.data)) ||
          (user===buyer && body.data.items.length!==0)))) throw new Error("Kotak notifikasi A5 "+operation+" HTTP "+res.status);
    }
    console.log("PASS resi, lini masa, isolasi notifikasi, penanda baca dan replay.");
    await smokeShop(key,buyer,applicant);
    const checkRevokedReviewer=await smokeSeller({key,admin,buyer,submit});
    sql(readFileSync(new URL("./marketing-scenario.sql",import.meta.url),"utf8"),
      "Skenario kunjungan dan atribusi A5");
    sql(readFileSync(new URL("./commerce-scenario.sql",import.meta.url),"utf8"),
      "Skenario kurir dan pembelian ulang A5");
    console.log("PASS checkout otomatis, pemetaan terlambat, konflik kota, klasifikasi seller dan Data toko (rollback).");
    await smoke(key,admin.token);
    // smokeSeller has revoked buyer. Use the still-active ordinary shop
    // account here to distinguish a missing capability (403) from expiry (401).
    if (photos) await smokeGallery(check,key,admin.token,applicant.token);
    sql(readFileSync(new URL("../../supabase/verification/ad05_analytics_local.sql",import.meta.url),"utf8"),
      "Validasi agregasi dan replay A5");
    console.log("PASS agregasi, statistik waktu, kelompok kecil dan replay pembayaran (rollback).");
    sql("delete from ongkirin_admin.operator_capabilities where operator_id=:'actor' and operation='ADM-ANALYTICS-MARKETING';","Uji izin terpisah",actor);
    await check(key,admin.token,"analytics-v1","ADM-ANALYTICS-MARKETING",{window_days:7},403);
    await check(key,admin.token,"analytics-v1","ADM-ANALYTICS-SYSTEM",{window_days:7});
    sql("insert into ongkirin_admin.operator_capabilities values (:'actor','ADM-ANALYTICS-MARKETING');","Pulihkan akses fixture",actor);
    sql("delete from auth.sessions where user_id=:'actor';","Cabut sesi tes",actor);
    await check(key,admin.token,"read-v1","ADM-CAP",{},401);
    await check(key,admin.token,"analytics-v1","ADM-ANALYTICS-SYSTEM",{window_days:7},401);
    await check(key,admin.token,"analytics-v1","ADM-ANALYTICS-MARKETING",{window_days:7},401);
    if (photos) await check(key,admin.token,"photos-local","ADM-PHOTO-L",{id:randomUUID()},401);
    await checkVisit(401);
    await checkRevokedReviewer();
    await checkFulfillment(admin.token,"ADM-SHIP",401);
    await checkFulfillment(admin.token,"ADM-APPROVE",401);
    await checkQueue(admin.token,401);
    console.log("PASS pengiriman, pemilik, sesi dicabut, penerimaan, replay dan stok (rollback).");
    console.log("PASS event pengunjung 200, operator 403, sesi dicabut 401, deduplikasi dan atribusi v2.");
    console.log("PASS tanpa sesi 401, user 403, operator 200, sesi dicabut 401.");
    return {
      revoke,
      async session(kind) {
        const account=kind==="applicant" ? applicant : kind==="operator" ? admin : null;
        if(!account) throw new Error("Jenis sesi tidak tersedia");
        const res=await submit("/auth/v1/token?grant_type=password",key,account.login);
        if(!res.ok) throw new Error("Login lokal gagal");
        const data=await res.json();
        if(data.user?.id!==account.id || !data.refresh_token || !data.access_token) throw new Error("Sesi tidak sesuai");
        // The applicant tab has no operator SDK client or long-lived refresh token.
        return kind==="applicant" ? data.access_token : data.refresh_token;
      },
    };
  } catch(error) {
    revoke();
    throw error;
  }
}
