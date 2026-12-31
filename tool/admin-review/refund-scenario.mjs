import {randomUUID} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {setTimeout as sleep} from 'node:timers/promises';
import {site} from '../admin-local-stack.mjs';

function check(ok,label) {
  if (!ok) throw new Error(label);
}

// All three actors are signed in on a fresh local GoTrue instance. Browser
// tests only get scenario handles. Tokens and test logins stay in this process.
export async function fixture({url,key,query}) {
  const endpoint = url+'/functions/v1/';
  for(let i=0;i<40;i++) {
    const ok=await fetch(url+'/auth/v1/health',{redirect:'error',signal:AbortSignal.timeout(1500)})
      .then(r=>r.ok,()=>false);
    if(ok)break;
    check(i<39,'Kong/Auth timeout');
    await sleep(500);
  }
  async function signup(){
    const response=await fetch(url+'/auth/v1/signup',{
      method:'POST',redirect:'error',signal:AbortSignal.timeout(12000),
      headers:{apikey:key,origin:site,'content-type':'application/json'},
      body:JSON.stringify({email:randomUUID()+'@example.invalid',password:randomUUID()+'1aA!'}),
    });
    check(response.ok,'Fixture signup HTTP '+response.status);
    const {user,access_token}=await response.json();
    check(user?.id && access_token,'Missing fixture session');
    return {id:user.id,token:access_token};
  }
  const actors={buyer:await signup(),staff:await signup(),other:await signup()};
  const buyer=actors.buyer.id;
  query('create table review_local.refund_test (id uuid primary key); revoke all on review_local.refund_test from public,anon,authenticated,service_role;',
    'Refund marker');
  query(readFileSync(new URL('./refund-fixture.sql',import.meta.url),'utf8'),'Refund fixture',{buyer,staff:actors.staff.id});

  function checkout(code){
    const data=JSON.parse(query("select review_local.fixture_checkout(:'buyer','REFUND-"+code+"');",'Checkout '+code,{buyer}));
    check(data.order_id && data.invoice_number && data.total===(code==='BW'?9500:8500),'Invalid E3 result');
    return {order_id:data.order_id,invoice_number:data.invoice_number,total:data.total};
  }
  const invoke=(role,body,route='order-fulfillment-v1')=>fetch(endpoint+encodeURIComponent(route),{
    method:'POST',redirect:'error',signal:AbortSignal.timeout(15000),
    headers:{origin:site,'content-type':'application/json',authorization:'Bearer '+actors[role].token},
    body:JSON.stringify(body),
  });
  async function expect(role,body,status=200){
    const response=await invoke(role,body);
    check(response.status===status,body.operation+' HTTP '+response.status+' expected '+status);
    return (await response.json()).data;
  }
  const first=checkout('BW');
  const order_id=first.order_id;
  check((await expect('buyer',{operation:'SHOP-PAY-BALANCE',order_id,total:first.total})).status==='processing','Initial purchase');
  check((await expect('staff',{operation:'ADM-SHIP',order_id})).status==='shipped','Initial dispatch');
  check((await expect('buyer',{operation:'SHOP-BALANCE'})).balance===0,'Expected zero after first debit');
  await expect('other',{operation:'SHOP-PROOF',order_id},404);
  await expect('buyer',{operation:'ADM-CASES',action:'complaints'},403);
  console.log('PASS Auth, fixture checkout, real internal debit 9500, dispatch, balance 0, owner and admin boundaries');

  let second;
  async function next(){
    if(!second){
      await expect('other',{operation:'SHOP-PROOF',order_id},404);
      // A premature click on Next must never approve a pending claim.
      const before=await expect('buyer',{operation:'SHOP-BALANCE'});
      check(before.balance===9500 && before.entries[0]?.kind==='refund','Missing prior approval');
      // Lost acknowledgment: replay the same approval on two connections.
      await Promise.all([1,2].map(()=>expect('staff',{operation:'ADM-SUPPORT',order_id,action:'approve_refund',revision:1})));
      const wallet=await expect('buyer',{operation:'SHOP-BALANCE'});
      check(wallet.balance===9500 && wallet.entries.length===2 && wallet.entries[0].kind==='refund','Refund replay');
      second=checkout('BM');
      console.log('PASS photo ownership, duplicate approval, one credit 9500, second checkout 8500');
    }
    return second;
  }
  async function verify(){
    check(second,'Second checkout missing');
    // Only retry a completed payment. The audit cannot pay on the user's behalf.
    check(query("select payment_status='paid' and status='processing' from public.orders where id=:'id';",
      'Check prior payment',{id:second.order_id})==='t','Missing prior payment');
    await Promise.all([1,2].map(()=>expect('buyer',{operation:'SHOP-PAY-BALANCE',order_id:second.order_id,total:8500})));
    const audit=query(`select
      (select count(*)=1 and bool_and(octet_length(photo)>128 and reason='damaged') from review_local.evidence)
      and (select count(*)=2 from review_local.support_events)
      and (select count(*)=3 and count(*) filter(where kind='refund')=1 from review_local.wallet_entries)
      and (select balance=1000 from review_local.wallet_accounts where owner_id=:'buyer')
      and (select count(*)=2 and bool_and(stock=4 and reserved_stock=0) from public.products where sku like 'REFUND-%')
      and (select count(*)=2 and bool_and(status='consumed') from public.e3_inventory_reservations)
      and (select count(*)=2 and bool_and(resolution='consumed') from public.e3_cart_claims)
      and (select count(*)=2 and bool_and(status='paid') from public.invoices)
      and (select count(*)=2 and bool_and(status='paid' and provider='ongkirin_balance') from public.payments)
      and not exists(select from public.e3_payment_events)
      and not exists(select from public.cart_items where user_id=:'buyer')
      and exists(select from public.orders where id=:'second' and payment_status='paid' and status='processing' and total=8500)
      and exists(select from public.orders where id=:'first' and payment_status='paid' and status='shipped' and total=9500);`,
      'Refund audit',{buyer,first:order_id,second:second.order_id});
    check(audit==='t','Database verification failed');
    console.log('PASS independent database audit: 1 credit, 2 debits, balance 1000, stocks 4/4, reserved 0, paid/processing, no Midtrans events');
  }
  return {first,next,verify,invoke};
}
