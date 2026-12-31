-- Synthetic A5 checkout only, no HTTP or provider. Roll back every branch.
begin;
do $$
declare
  target uuid;
  buyer uuid;
  outsider uuid;
  buyer_sid uuid:=gen_random_uuid();
  outsider_sid uuid:=gen_random_uuid();
  op uuid;
  op_sid uuid;
  result jsonb;
  original jsonb;
  after_cancel jsonb;
  payload jsonb:=jsonb_build_object('photo','/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAMCAgMCAgMDAwMEAwMEBQgFBQQEBQoHBwYIDAoMDAsKCwsNDhIQDQ4RDgsLEBYQERMUFRUVDA8XGBYUGBIUFRT/2wBDAQMEBAUEBQkFBQkUDQsNFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBT/wAARCAAQABADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD8qqKKKAP/2Q==','description','Barang yang saya pesan ternyata berbeda dengan ukuran yang saya butuhkan saat ini','reason','wrong_variant');
  pending_id uuid;
  amount bigint;
begin
  if inet_client_addr() is not null or to_regclass('review_local.operator') is null then raise exception 'A5 socket required'; end if;
  if exists(select from pg_class c cross join unnest(array['anon','authenticated','service_role']) r
      where c.relnamespace='review_local'::regnamespace and c.relname in
        ('evidence','wallet_entries','wallet_accounts','verified_sales','support_events','case_history','case_heads','support_operators')
        and ((c.relkind<>'v' and not c.relrowsecurity) or exists(select from pg_policy where polrelid=c.oid)
          or has_table_privilege(r,c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
          or has_any_column_privilege(r,c.oid,'SELECT,INSERT,UPDATE,REFERENCES')))
    or exists(select from unnest(array['anon','authenticated']) r
      where has_function_privilege(r,'public.review_support_v1(uuid,uuid,text,uuid,text,integer)','EXECUTE')
        or has_function_privilege(r,'public.review_store_v1(uuid,uuid,text,uuid,jsonb)','EXECUTE')
        or has_function_privilege(r,'review_local.support_request(uuid,uuid,text,uuid,text,integer)','EXECUTE'))
    then raise exception 'Unsafe support grants'; end if;
  select o.id,o.user_id into strict target,buyer from public.orders o join public.stores st on st.id=o.store_id
    where st.code='A5-LOCAL' and o.status='processing' and o.payment_status='paid';
  select o.user_id into strict outsider from public.orders o join public.stores st on st.id=o.store_id
    where st.code='A5-LOCAL' and o.user_id<>buyer limit 1;
  select a.id,s.id into strict op,op_sid from review_local.operator a join auth.sessions s on s.user_id=a.id
    order by s.created_at desc limit 1;
  insert into auth.sessions(id,user_id) values(buyer_sid,buyer),(outsider_sid,outsider);
  insert into review_local.support_operators values(op) on conflict do nothing;
  if public.review_support_v1(buyer,buyer_sid,'SHOP-SUPPORT',target,'damaged',0)->>'outcome' is distinct from 'not_found'
    then raise exception 'Scope bypass'; end if;
  insert into review_local.order_evidence(order_id) values(target) on conflict do nothing;
  update ongkirin_admin.demo_order_cohort c set fixture_run=sc.batch
    from review_local.store_scope sc join public.orders o on o.store_id=sc.store_id where o.id=target and c.order_id=target;
  if public.review_support_v1(buyer,buyer_sid,'SHOP-SUPPORT',target,'damaged',0)->>'outcome' is distinct from 'fulfillment_conflict'
    or public.review_support_v1(outsider,outsider_sid,'SHOP-SUPPORT',target,'damaged',0)->>'outcome' is distinct from 'not_found'
    or public.review_support_v1(buyer,buyer_sid,'ADM-CASES',null,'closed',null)->>'outcome' is distinct from 'forbidden'
    then raise exception 'Actor or timing bypass'; end if;
  select jsonb_object_agg(id,jsonb_build_array(stock,reserved_stock)) into original from public.products;
  begin
    if public.review_store_v1(buyer,buyer_sid,'SHOP-REQUEST',target,payload-'photo')->>'outcome' is distinct from 'invalid_request'
      or public.review_store_v1(buyer,buyer_sid,'SHOP-REQUEST',target,payload||'{"description":"satu dua tiga empat lima enam tujuh delapan sembilan"}')->>'outcome' is distinct from 'invalid_request'
      or public.review_store_v1(buyer,buyer_sid,'SHOP-REQUEST',target,payload||'{"amount":1}')->>'outcome' is distinct from 'invalid_request'
      or exists(select from review_local.evidence where order_id=target)
      then raise exception 'Invalid proof accepted'; end if;
    result:=public.review_store_v1(buyer,buyer_sid,'SHOP-REQUEST',target,payload);
    if result#>>'{data,cancellation}' is distinct from 'requested'
      or not exists(select from jsonb_array_elements(public.review_support_v1(op,op_sid,'ADM-CASES',null,'complaints',null)
        #>'{data,items}') r where r->>'order_id'=target::text and r->>'action'='requested')
      or public.review_store_v1(buyer,buyer_sid,'SHOP-REQUEST',target,payload)->'data' is distinct from result->'data'
      or public.review_store_v1(buyer,buyer_sid,'SHOP-REQUEST',target,payload||'{"reason":"duplicate"}')->>'outcome' is distinct from 'fulfillment_conflict'
      or public.review_store_v1(outsider,outsider_sid,'SHOP-PROOF',target,'{}')->>'outcome' is distinct from 'not_found'
      or public.review_store_v1(op,op_sid,'ADM-PROOF',target,'{}')#>>'{data,photo}' is distinct from payload->>'photo'
      then raise exception 'Proof scope, replay or projection failed'; end if;
    perform public.review_fulfillment_v1(op,op_sid,'ADM-APPROVE',target);
    select jsonb_object_agg(id,jsonb_build_array(stock,reserved_stock)) into after_cancel from public.products;
    if after_cancel=original or public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-FULFILLMENT',target)
        #>>'{data,support,history,0,action}' is distinct from 'cancel_refund'
      or not exists(select from jsonb_array_elements(public.review_support_v1(op,op_sid,'ADM-CASES',null,'refunds',null)
        #>'{data,items}') r where r->>'order_id'=target::text)
      then raise exception 'Cancellation not queued'; end if;
    if public.review_support_v1(buyer,buyer_sid,'SHOP-SUPPORT',target,'confirm_funds',1)->>'outcome' is distinct from 'fulfillment_conflict'
      then raise exception 'Early refund confirmation'; end if;
    select total into amount from public.orders where id=target;
    perform public.review_fulfillment_v1(op,op_sid,'ADM-APPROVE',target);
    if (public.review_store_v1(buyer,buyer_sid,'SHOP-BALANCE',null,'{}')#>>'{data,balance}')::bigint is distinct from amount
      or not exists(select from review_local.case_heads where order_id=target and bucket='refunds')
      or after_cancel is distinct from (select jsonb_object_agg(id,jsonb_build_array(stock,reserved_stock)) from public.products)
      or (select count(*) from review_local.cancellation_lines where order_id=target)<>1
      or not exists(select from public.orders where id=target and status='cancelled' and payment_status='paid')
      then raise exception 'Refund replay, stock or order status mismatch'; end if;
    raise exception using errcode='Z4601';
  exception when sqlstate 'Z4601' then null; end;
  perform public.review_fulfillment_v1(op,op_sid,'ADM-SHIP',target);
  begin
    perform public.review_store_v1(buyer,buyer_sid,'SHOP-ISSUE',target,payload||'{"reason":"missing_package"}');
    if public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-RECEIVE',target)->>'outcome' is distinct from 'fulfillment_conflict'
      or public.review_support_v1(buyer,buyer_sid,'SHOP-SUPPORT',target,'wrong_item',0)->>'outcome' is distinct from 'fulfillment_conflict'
      then raise exception 'Complaint bypass'; end if;
    perform public.review_inbox_v1(buyer,buyer_sid,'SHOP-READ',target,'support',null);
    perform public.review_support_v1(op,op_sid,'ADM-SUPPORT',target,'check_delivery',1);
    if not exists(select from jsonb_array_elements(public.review_inbox_v1(buyer,buyer_sid,'SHOP-INBOX',null,null,true)#>'{data,items}') r
      where r->>'order_id'=target::text and r->>'kind'='support') then raise exception 'New update lost'; end if;
    perform public.review_support_v1(buyer,buyer_sid,'SHOP-SUPPORT',target,'reopen',2);
    perform public.review_support_v1(op,op_sid,'ADM-SUPPORT',target,'check_delivery',3);
    perform public.review_support_v1(buyer,buyer_sid,'SHOP-SUPPORT',target,'accept_solution',4);
    if public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-RECEIVE',target)#>>'{data,status}' is distinct from 'completed'
      then raise exception 'Accepted solution did not unlock receipt'; end if;
    raise exception using errcode='Z4601';
  exception when sqlstate 'Z4601' then null; end;
  perform public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-RECEIVE',target);
  if public.review_support_v1(buyer,buyer_sid,'SHOP-SUPPORT',target,'missing_package',0)->>'outcome' is distinct from 'fulfillment_conflict'
    then raise exception 'Complaint contradicts receipt'; end if;
  perform public.review_store_v1(buyer,buyer_sid,'SHOP-ISSUE',target,payload||'{"reason":"damaged"}');
  if public.review_support_v1(op,op_sid,'ADM-SUPPORT',target,'approve_refund',1)#>>'{data,support,history,-1,action}' is distinct from 'approve_refund'
    or public.review_support_v1(op,op_sid,'ADM-SUPPORT',target,'confirm_funds',2)->>'outcome' is distinct from 'fulfillment_conflict'
    or original is distinct from (select jsonb_object_agg(id,jsonb_build_array(stock,reserved_stock)) from public.products)
    or not exists(select from public.payments where order_id=target and status='paid')
    or not exists(select from public.invoices where order_id=target and status='paid')
    then raise exception 'Complaint altered financial or inventory evidence'; end if;
  if public.review_support_v1(op,op_sid,'ADM-SUPPORT',target,'approve_refund',1)#>>'{data,support,credited_at}' is null
    or (select count(*) from review_local.wallet_entries where order_id=target)<>1
    then raise exception 'Duplicate refund'; end if;
  select o.id,o.total into strict pending_id,amount from public.orders o join public.stores st on st.id=o.store_id
    where st.code='A5-LOCAL' and o.user_id=buyer and o.status='pending' and not o.fulfillment_review;
  insert into review_local.order_evidence(order_id) values(pending_id) on conflict do nothing;
  update ongkirin_admin.demo_order_cohort c set fixture_run=sc.batch from review_local.store_scope sc
    join public.orders o on o.store_id=sc.store_id where o.id=pending_id and c.order_id=pending_id;
  payload:=jsonb_build_object('total',amount);
  result:=public.review_store_v1(buyer,buyer_sid,'SHOP-PAY-BALANCE',pending_id,payload);
  if result->>'outcome' is distinct from 'fulfillment_conflict' or exists(select from review_local.wallet_entries where order_id=pending_id)
    or original is distinct from (select jsonb_object_agg(id,jsonb_build_array(stock,reserved_stock)) from public.products)
    then raise exception 'Insufficient balance did not roll back'; end if;
  -- Synthetic starting funds in this rollback-only test.
  update review_local.wallet_accounts set balance=amount where owner_id=buyer;
  begin
    perform public.claim_payment_session(buyer,pending_id);
    if public.review_store_v1(buyer,buyer_sid,'SHOP-PAY-BALANCE',pending_id,payload)->>'outcome' is distinct from 'fulfillment_conflict'
      then raise exception 'Active Snap bypass'; end if;
    raise exception using errcode='Z4601';
  exception when sqlstate 'Z4601' then null; end;
  if public.review_store_v1(buyer,buyer_sid,'SHOP-PAY-BALANCE',pending_id,'{"total":1}')->>'outcome' is distinct from 'fulfillment_conflict'
    then raise exception 'Price mismatch'; end if;
  result:=public.review_store_v1(buyer,buyer_sid,'SHOP-PAY-BALANCE',pending_id,payload);
  if result#>>'{data,status}' is distinct from 'processing' then raise exception 'Spend failed %',result->>'outcome'; end if;
  if public.review_store_v1(buyer,buyer_sid,'SHOP-PAY-BALANCE',pending_id,payload)->'data' is distinct from result->'data'
    or (select count(*) from review_local.wallet_entries where order_id=pending_id)<>1
    or (select balance from review_local.wallet_accounts where owner_id=buyer)<>0
    or exists(select from public.e3_payment_events where order_id=pending_id)
    or not exists(select from public.e3_inventory_reservations where order_id=pending_id and status='consumed')
    or public.review_fulfillment_v1(op,op_sid,'ADM-SHIP',pending_id)#>>'{data,status}' is distinct from 'shipped'
    then raise exception 'Spend replay or dispatch failed'; end if;
  delete from review_local.support_operators where operator_id=op;
  if public.review_fulfillment_v1(op,op_sid,'ADM-FULFILLMENT',target)#>>'{data,support}' is not null
    or public.review_support_v1(op,op_sid,'ADM-SUPPORT',target,'start_review',2)->>'outcome' is distinct from 'forbidden'
    then raise exception 'Revoked scope bypass'; end if;
  delete from auth.sessions where id=buyer_sid;
  if public.review_support_v1(buyer,buyer_sid,'SHOP-SUPPORT',target,'damaged',0)->>'outcome' is distinct from 'auth_required'
    then raise exception 'Revoked session bypass'; end if;
end $$;
rollback;
