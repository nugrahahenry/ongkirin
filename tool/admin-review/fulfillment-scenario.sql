-- No persistent shipment or Auth change. Enroll only the original A5-LOCAL
-- fixture inside this transaction. No provider or Sandbox checkout is created.
begin;
do $$
declare
  target uuid;
  owner_id uuid;
  owner_sid uuid := gen_random_uuid();
  other_id uuid;
  other_sid uuid := gen_random_uuid();
  operator_id uuid;
  operator_sid uuid;
  before_stock jsonb;
  snap jsonb;
  done jsonb;
begin
  if inet_client_addr() is not null or to_regclass('review_local.operator') is null
    then raise exception 'Requires A5 socket'; end if;
  if exists(select from pg_class c cross join unnest(array['anon','authenticated','service_role']) r
    where c.relnamespace='review_local'::regnamespace and c.relname in ('shipping_operators','fulfillment_events','waybills','order_reads','order_updates')
      and ((c.relkind<>'v' and not c.relrowsecurity) or exists(select from pg_policy where polrelid=c.oid)
        or has_table_privilege(r,c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
        or has_any_column_privilege(r,c.oid,'SELECT,INSERT,UPDATE,REFERENCES')))
    or exists(select from pg_proc p where p.oid in (
        'public.review_dispatch_v1(uuid,uuid,text,uuid,text)'::regprocedure,
        'public.review_inbox_v1(uuid,uuid,text,uuid,text,boolean)'::regprocedure,
        'public.review_fulfillment_v1(uuid,uuid,text,uuid)'::regprocedure,
        'review_local.fulfillment_request(uuid,uuid,text,uuid)'::regprocedure)
      and (has_function_privilege('anon',p.oid,'EXECUTE') or has_function_privilege('authenticated',p.oid,'EXECUTE')
        or not has_function_privilege('service_role',p.oid,'EXECUTE')))
    then raise exception 'Unsafe fulfillment permissions'; end if;

  select o.id,o.user_id into strict target,owner_id from public.orders o
    join public.stores st on st.id=o.store_id and st.code='A5-LOCAL'
    where o.status='processing' and o.payment_status='paid';
  select o.user_id into strict other_id from public.orders o
    join public.stores st on st.id=o.store_id and st.code='A5-LOCAL'
    where o.user_id<>owner_id limit 1;
  select op.id,s.id into strict operator_id,operator_sid from review_local.operator op
    join auth.sessions s on s.user_id=op.id order by s.created_at desc limit 1;
  insert into auth.sessions(id,user_id) values(owner_sid,owner_id),(other_sid,other_id);
  -- Compare the complete buyer and operator projections with matching feature access.
  insert into review_local.support_operators values(operator_id) on conflict do nothing;
  if public.review_fulfillment_v1(operator_id,operator_sid,'ADM-SHIP',target)->>'outcome' is distinct from 'not_found'
    then raise exception 'Scope leaked'; end if;
  insert into review_local.order_evidence(order_id) values(target) on conflict do nothing;
  update ongkirin_admin.demo_order_cohort c set fixture_run=sc.batch
    from review_local.store_scope sc join public.orders o on o.store_id=sc.store_id
    where c.order_id=o.id and o.id=target;

  if public.review_fulfillment_v1(owner_id,owner_sid,'ADM-SHIP',target)->>'outcome' is distinct from 'forbidden'
    or public.review_fulfillment_v1(operator_id,operator_sid,'SHOP-RECEIVE',target)->>'outcome' is distinct from 'forbidden'
    or public.review_fulfillment_v1(owner_id,owner_sid,'SHOP-RECEIVE',target)->>'outcome' is distinct from 'fulfillment_conflict'
    then raise exception 'Actor or sequence bypass'; end if;
  update public.orders set fulfillment_review=true where id=target;
  if public.review_fulfillment_v1(operator_id,operator_sid,'ADM-SHIP',target)->>'outcome' is distinct from 'fulfillment_conflict'
    then raise exception 'Review bypass'; end if;
  update public.orders set fulfillment_review=false where id=target;
  update public.e3_payment_events set gross_amount=gross_amount+1 where order_id=target;
  if public.review_fulfillment_v1(operator_id,operator_sid,'ADM-SHIP',target)->>'outcome' is distinct from 'fulfillment_conflict'
    then raise exception 'Payment evidence bypass'; end if;
  update public.e3_payment_events set gross_amount=gross_amount-1 where order_id=target;

  select jsonb_object_agg(id,jsonb_build_array(stock,reserved_stock)) into before_stock from public.products;
  if public.review_dispatch_v1(operator_id,operator_sid,'ADM-RESI',target,'TEST-4401')->>'outcome' is distinct from 'fulfillment_conflict'
    or public.review_dispatch_v1(operator_id,operator_sid,'ADM-SHIP',target,'----')->>'outcome' is distinct from 'invalid_request'
    then raise exception 'Invalid waybill or sequence accepted'; end if;
  -- Test a combined dispatch and roll back just this branch for the delayed case.
  begin
    snap:=public.review_dispatch_v1(operator_id,operator_sid,'ADM-SHIP',target,'TEST-4401')->'data';
    if snap->>'awb' is distinct from 'TEST-4401' or snap->>'awb_added_at' is not null
      or public.review_dispatch_v1(operator_id,operator_sid,'ADM-SHIP',target,'TEST-4401')->'data' is distinct from snap
      or public.review_dispatch_v1(operator_id,operator_sid,'ADM-SHIP',target,'TEST-4402')->>'outcome' is distinct from 'fulfillment_conflict'
      then raise exception 'Combined dispatch or replay failed'; end if;
    raise exception using errcode='Z4001';
  exception when sqlstate 'Z4001' then null;
  end;
  -- A collision on another order must undo the entire dispatch, including the notification.
  begin
    insert into review_local.waybills(order_id,courier,awb,actor,at_dispatch)
      select prior.id,lower(btrim(current_order.courier_code)),'TEST-4405',operator_id,true
      from public.orders current_order
      join public.orders prior on prior.store_id=current_order.store_id and prior.status='completed'
      where current_order.id=target order by prior.id limit 1;
    if not found then raise exception 'Missing completed A5 fixture'; end if;
    if public.review_dispatch_v1(operator_id,operator_sid,'ADM-SHIP',target,'TEST-4405')->>'outcome'
        is distinct from 'fulfillment_conflict'
      then raise exception 'Duplicate courier waybill accepted'; end if;
    if not exists(select from public.orders where id=target and status='processing')
      or exists(select from review_local.fulfillment_events where order_id=target)
      or exists(select from review_local.waybills where order_id=target)
      or exists(select from review_local.order_updates where order_id=target and kind='shipped')
      then raise exception 'Partial dispatch persisted after waybill conflict'; end if;
    raise exception using errcode='Z4002';
  exception when sqlstate 'Z4002' then null;
  end;
  snap:=public.review_fulfillment_v1(operator_id,operator_sid,'ADM-SHIP',target)->'data';
  if snap->>'status' is distinct from 'shipped' or snap->>'shipped_at' is null or snap->>'received_at' is not null
    or public.review_fulfillment_v1(operator_id,operator_sid,'ADM-SHIP',target)->'data' is distinct from snap
    or public.review_fulfillment_v1(owner_id,owner_sid,'SHOP-FULFILLMENT',target)->'data' is distinct from snap
    then raise exception 'Shipment or replay failed'; end if;
  if public.review_fulfillment_v1(other_id,other_sid,'SHOP-RECEIVE',target)->>'outcome' is distinct from 'not_found'
    or public.review_fulfillment_v1(other_id,other_sid,'SHOP-FULFILLMENT',target)->>'outcome' is distinct from 'not_found'
    then raise exception 'Order owner bypass'; end if;
  snap:=public.review_dispatch_v1(operator_id,operator_sid,'ADM-RESI',target,'TEST-4403')->'data';
  if snap->>'awb_added_at' is null or snap->>'awb' is distinct from 'TEST-4403'
    or public.review_fulfillment_v1(owner_id,owner_sid,'SHOP-FULFILLMENT',target)->'data' is distinct from snap
    or public.review_dispatch_v1(operator_id,operator_sid,'ADM-RESI',target,'TEST-4403')->'data' is distinct from snap
    or public.review_dispatch_v1(operator_id,operator_sid,'ADM-RESI',target,'TEST-4404')->>'outcome' is distinct from 'fulfillment_conflict'
    then raise exception 'Delayed waybill or overwrite'; end if;
  done:=public.review_fulfillment_v1(owner_id,owner_sid,'SHOP-RECEIVE',target)->'data';
  if done->>'status' is distinct from 'completed' or done->>'received_at' is null
    or public.review_fulfillment_v1(owner_id,owner_sid,'SHOP-RECEIVE',target)->'data' is distinct from done
    or public.review_fulfillment_v1(operator_id,operator_sid,'ADM-SHIP',target)->'data' is distinct from done
    or public.review_fulfillment_v1(operator_id,operator_sid,'ADM-FULFILLMENT',target)->'data' is distinct from done
    or (select count(*) from review_local.fulfillment_events where order_id=target)<>2
    or not exists(select from public.orders where id=target and status='completed' and payment_status='paid')
    or before_stock is distinct from (select jsonb_object_agg(id,jsonb_build_array(stock,reserved_stock)) from public.products)
    then raise exception 'Receipt, inventory or replay failed'; end if;
  if (select count(*) from review_local.order_updates where order_id=target)<>4
    or public.review_inbox_v1(other_id,other_sid,'SHOP-READ',target,'completed',null)->>'outcome' is distinct from 'not_found'
    or public.review_inbox_v1(owner_id,owner_sid,'ADM-INBOX',null,null,false)->>'outcome' is distinct from 'forbidden'
    or public.review_inbox_v1(owner_id,owner_sid,'SHOP-INBOX',null,null,true)#>>'{data,unread_count}' is distinct from '4'
    or public.review_inbox_v1(owner_id,owner_sid,'SHOP-INBOX',target,'waybill',false)#>>'{data,items,0,kind}' is distinct from 'shipped'
    then raise exception 'Inbox authorization, chronology or cursor failed'; end if;
  perform public.review_inbox_v1(owner_id,owner_sid,'SHOP-READ',target,'completed',null);
  perform public.review_inbox_v1(owner_id,owner_sid,'SHOP-READ',target,'completed',null);
  if public.review_inbox_v1(owner_id,owner_sid,'SHOP-INBOX',null,null,true)#>>'{data,unread_count}' is distinct from '3'
    or (select count(*) from review_local.order_reads where order_id=target)<>1
    or public.review_inbox_v1(operator_id,operator_sid,'ADM-INBOX',null,null,false)->>'outcome' is distinct from 'ready'
    then raise exception 'Read marker or inbox replay failed'; end if;
  delete from auth.sessions where id=owner_sid;
  delete from review_local.shipping_operators;
  if public.review_inbox_v1(owner_id,owner_sid,'SHOP-INBOX',null,null,false)->>'outcome' is distinct from 'auth_required'
    or public.review_fulfillment_v1(owner_id,owner_sid,'SHOP-RECEIVE',target)->>'outcome' is distinct from 'auth_required'
    or public.review_fulfillment_v1(operator_id,operator_sid,'ADM-SHIP',target)->>'outcome' is distinct from 'forbidden'
    then raise exception 'Revoked replay accepted'; end if;
end $$;
rollback;
