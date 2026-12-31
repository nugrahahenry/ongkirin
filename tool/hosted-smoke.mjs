// All SQL and API traffic stays inside an isolated, disposable Docker project.
import {withRefundStack} from './admin-local-stack.mjs';
import {candidate} from './hosted-release.mjs';
import {fixture} from './admin-review/refund-scenario.mjs';
import {readFileSync} from 'node:fs';

await withRefundStack(async database=>{
  const {query}=database;
  const inventory=JSON.parse(query(readFileSync('supabase/verification/hosted_release_inventory.sql','utf8'),'Release inventory'));
  if(inventory.missing_rpc?.length || inventory.unexpected_grants_or_overloads.length ||
      inventory.tables_missing_or_no_rls.length || inventory.unsafe_order_writes || inventory.review_schema ||
      !inventory.admin_schema || !inventory.operations_schema) throw Error('Invalid hosted inventory');
  console.log('PASS 19 RPCs, API grants, 15 RLS tables, no review_local schema');
  const checks=JSON.parse(query(readFileSync('supabase/verification/hosted_pilot_postflight.sql','utf8'),'Pilot postflight'));
  if(checks.pilot_rpc_ok!==true || checks.triggers_ok!==true || checks.private_table_count!==33 ||
      checks.private_tables_locked!==true || checks.private_schemas_locked!==true ||
      checks.enrollment_empty!==true || checks.client_can_set_cancellation!==false)
    throw Error('Pilot postflight failed before enrollment');
  console.log('PASS 33 private tables, pilot grants, triggers, cancellation and empty enrollment');
  // Only the fixture SQL uses this adapter. Production SQL is tested byte for byte.
  const scenario=await fixture({...database,query:(source,label,vars)=>{
    const result=query(source.replaceAll('review_local.', 'ongkirin_ops.'),label,vars);
    if(label==='Refund fixture')query(`
      insert into ongkirin_ops.participants select id from public.profiles where role='user';
      insert into ongkirin_ops.seller_reviewers select id from ongkirin_ops.operator;
      insert into ongkirin_admin.operator_capabilities(operator_id,operation)
      select o.id,v from ongkirin_ops.operator o cross join unnest(array[
        'ADM-CAP','ADM-STORES','ADM-PROFILE','ADM-METRICS-P','ADM-CATALOG-L','ADM-STOCK',
        'ADM-CREATE','ADM-EDIT','ADM-ACTIVE','ADM-METRICS-O','ADM-ANALYTICS-SYSTEM','ADM-ANALYTICS-MARKETING'
      ]) v;`,'Disposable operator');
    return result;
  }});
  async function call(route,operation,body={},role='staff',expected=200){
    const res=await scenario.invoke(role,{operation,...body},route);
    if(res.status!==expected) throw Error(route+' '+operation+' HTTP '+res.status+' expected '+expected);
    return (await res.json()).data;
  }
  await call('admin-read-v1','ADM-CAP',{},'buyer',403);
  for(const op of ['ADM-CAP','ADM-PROFILE','ADM-STORES']) await call('admin-read-v1',op);
  const catalog=await call('admin-catalog-read-v2','ADM-CATALOG-L');
  await call('admin-stock-v1','ADM-STOCK-GET',{id:catalog.items[0].id});
  await call('admin-catalog-write-v1','ADM-CREATE-GET');
  await call('admin-orders-read-v1','ADM-ORDER-L',{limit:10});
  console.log('PASS admin A1-A4 reads, buyer 403');
  await call('marketing-events-v1','CATALOG',{},'buyer');
  const report=await call('admin-analytics-v1','ADM-ANALYTICS-MARKETING',{window_days:30});
  if(report.scenario!=null) throw Error('Unexpected analytics fixture');
  await call('admin-analytics-v1','ADM-ANALYTICS-SYSTEM',{window_days:7});
  const seller='seller-applications-v1';
  await call(seller,'QUEUE',{},'buyer',403);
  const application=await call(seller,'APPLY',{business:'reseller',volume:'medium',confirmed:true,previous_id:null},'buyer');
  await call(seller,'REVIEW',{application_id:application.application_id,decision:'approved',confirmed:true,reason:null});
  if((await call(seller,'STATUS',{},'buyer')).state!=='active' ||
      query("select count(*) from ongkirin_ops.seller_applications where state='approved';",'Seller approval')!=='1')
    throw Error('Missing seller approval');
  console.log('PASS marketing, analytics without scenarios, seller approval');
  const first=scenario.first.order_id;
  const store=JSON.parse(query(readFileSync('supabase/verification/hosted_store_readiness.sql','utf8'),'Store checks'));
  if(!store.active_demo_store_configured || !store.purchasable_demo_sku || !store.demo_inventory_consistent ||
     store.other_store_or_product_active || store.missing_consumer_columns.length ||
     !store.service_quote_reads || !store.cart_grants)throw Error('Unexpected shop readiness');
  console.log('PASS store, SKU, reservations and consumer/service grants');
  const check=async(role,body,status)=>{
    const res=await scenario.invoke(role,{order_id:first,...body});
    if(res.status!==status)throw Error(body.operation+' HTTP '+res.status+' expected '+status);
    return (await res.json()).data;
  };
  const proof=readFileSync('test/order_cancellation_test.dart','utf8').match(/['"](\/9j\/[A-Za-z0-9+/=]+)['"]/);
  if(!proof)throw Error('Missing JPEG test fixture');
  const issue={operation:'SHOP-ISSUE',reason:'damaged',description:'Kemasan pengaman robek ketika barang diterima dan lapisan dalamnya sudah rusak sekali',photo:proof[1]};
  await check('buyer',{...issue,description:'terlalu pendek'},422);
  await check('buyer',issue,200);
  await check('other',{operation:'SHOP-PROOF'},404);
  await check('staff',{operation:'ADM-PROOF'},200);
  await check('staff',{operation:'ADM-SUPPORT',action:'approve_refund',revision:1},200);
  const next=await scenario.next();
  await check('buyer',{operation:'SHOP-PAY-BALANCE',order_id:next.order_id,total:next.total},200);
  await scenario.verify();
  query(`delete from ongkirin_ops.participants;
    delete from auth.sessions where user_id in (select id from ongkirin_ops.operator);`, 'Disposable revocation');
  await call(seller,'STATUS',{},'buyer',403);
  await call('marketing-events-v1','CATALOG',{},'buyer',403);
  await call('order-fulfillment-v1','SHOP-BALANCE',{},'buyer',403);
  await call('admin-read-v1','ADM-CAP',{},'staff',401);
  console.log('PASS removed participant 403 and revoked operator session 401');
},{releaseSql:candidate()});
