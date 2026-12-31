-- A5 synthetic orders only. No provider calls. Discard every change.
begin;
do $$
declare
  pending_id uuid;
  paid_id uuid;
  buyer uuid;
  other_user uuid;
  buyer_sid uuid := gen_random_uuid();
  other_sid uuid := gen_random_uuid();
  operator_id uuid;
  operator_sid uuid;
  product uuid;
  stock_before integer;
  held_before integer;
  units integer;
  previous_cart jsonb;
  response jsonb;
  snapshot jsonb;
  phase text;
  event record;
begin
  if inet_client_addr() is not null or to_regclass('review_local.operator') is null
    then raise exception 'A5 socket required'; end if;
  if exists(select from pg_class c cross join unnest(array['anon','authenticated','service_role']) r
    where c.relnamespace='review_local'::regnamespace and c.relname in ('cancellations','cancellation_lines')
      and (not c.relrowsecurity or exists(select from pg_policy where polrelid=c.oid)
        or has_table_privilege(r,c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
        or has_any_column_privilege(r,c.oid,'SELECT,INSERT,UPDATE,REFERENCES')))
    or exists(select from unnest(array['anon','authenticated','service_role']) r
      where has_function_privilege(r,'review_local.cancel_order(uuid,uuid,text,boolean)','EXECUTE'))
    then raise exception 'Unsafe cancellation grants'; end if;
  select o.id,o.user_id into strict paid_id,buyer from public.orders o
    join public.stores st on st.id=o.store_id and st.code='A5-LOCAL' where o.status='processing';
  select o.id into strict pending_id from public.orders o
    join public.stores st on st.id=o.store_id and st.code='A5-LOCAL'
    where o.status='pending' and o.user_id=buyer and not o.fulfillment_review;
  select o.user_id into strict other_user from public.orders o
    join public.stores st on st.id=o.store_id and st.code='A5-LOCAL' where o.user_id<>buyer limit 1;
  select op.id,s.id into strict operator_id,operator_sid from review_local.operator op
    join auth.sessions s on s.user_id=op.id order by s.created_at desc limit 1;
  insert into auth.sessions(id,user_id) values(buyer_sid,buyer),(other_sid,other_user);
  insert into review_local.support_operators values(operator_id) on conflict do nothing;
  if public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-CANCEL',pending_id)->>'outcome' is distinct from 'not_found'
    then raise exception 'Scope leaked'; end if;
  insert into review_local.order_evidence(order_id) values(pending_id),(paid_id) on conflict do nothing;
  update ongkirin_admin.demo_order_cohort c set fixture_run=sc.batch
    from review_local.store_scope sc join public.orders o on o.store_id=sc.store_id
    where c.order_id=o.id and o.id in (pending_id,paid_id);

  if public.review_fulfillment_v1(other_user,other_sid,'SHOP-CANCEL',pending_id)->>'outcome' is distinct from 'not_found'
    or public.review_fulfillment_v1(buyer,buyer_sid,'ADM-APPROVE',paid_id)->>'outcome' is distinct from 'forbidden'
    or public.review_fulfillment_v1(operator_id,operator_sid,'SHOP-REQUEST',paid_id)->>'outcome' is distinct from 'forbidden'
    or public.review_fulfillment_v1(operator_id,operator_sid,'ADM-APPROVE',paid_id)->>'outcome' is distinct from 'fulfillment_conflict'
    or public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-CANCEL',paid_id)->>'outcome' is distinct from 'fulfillment_conflict'
    or public.review_fulfillment_v1(operator_id,operator_sid,'ADM-CANCEL',paid_id)->>'outcome' is distinct from 'fulfillment_conflict'
    then raise exception 'Actor or payment boundary bypass'; end if;
  select p.id,p.stock,p.reserved_stock,r.quantity into strict product,stock_before,held_before,units
    from public.e3_inventory_reservations r join public.products p on p.id=r.product_id where r.order_id=pending_id;
  select jsonb_agg(to_jsonb(c) order by c.id) into previous_cart from public.cart_items c where c.user_id=buyer;

  -- No cancellation if session creation wins. A retryable provider attempt cannot release inventory.
  begin
    perform public.claim_payment_session(buyer,pending_id);
    foreach phase in array array['creating','unknown','ready','terminal','not_started'] loop
      update public.e3_payment_sessions set state=phase,snap_token='fixture',redirect_url='fixture',provider_status='cancel'
        where order_id=pending_id;
      if public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-FULFILLMENT',pending_id)#>>'{data,cancellation}' is distinct from 'protected'
        or public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-CANCEL',pending_id)->>'outcome' is distinct from 'fulfillment_conflict'
        or public.review_fulfillment_v1(operator_id,operator_sid,'ADM-CANCEL',pending_id)->>'outcome' is distinct from 'fulfillment_conflict'
        then raise exception 'Payment protection failed %',phase; end if;
    end loop;
    raise exception using errcode='Z4201';
  exception when sqlstate 'Z4201' then null; end;
  begin
    update public.e3_cart_claims set quantity=quantity+1 where order_id=pending_id;
    if public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-CANCEL',pending_id)->>'outcome' is distinct from 'fulfillment_conflict'
      then raise exception 'Bad claim accepted'; end if;
    raise exception using errcode='Z4201';
  exception when sqlstate 'Z4201' then null; end;
  begin
    response:=public.review_fulfillment_v1(operator_id,operator_sid,'ADM-CANCEL',pending_id);
    if response#>>'{data,cancellation}' is distinct from 'released'
      or public.review_fulfillment_v1(operator_id,operator_sid,'ADM-CANCEL',pending_id)->'data' is distinct from response->'data'
      then raise exception 'Admin release failed'; end if;
    raise exception using errcode='Z4201';
  exception when sqlstate 'Z4201' then null; end;

  response:=public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-CANCEL',pending_id);
  if response#>>'{data,cancellation}' is distinct from 'released'
    or public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-CANCEL',pending_id)->'data' is distinct from response->'data'
    or not exists(select from public.products where id=product and stock=stock_before and reserved_stock=held_before-units)
    or exists(select from public.e3_checkout_requests where order_id=pending_id and active_cart_claim)
    or exists(select from public.e3_cart_claims where order_id=pending_id and resolution<>'released')
    or exists(select from public.e3_inventory_reservations where order_id=pending_id and status<>'released')
    or not exists(select from public.invoices where order_id=pending_id and status='cancelled')
    or exists(select from public.payments where order_id=pending_id)
    or (select jsonb_agg(to_jsonb(c) order by c.id) from public.cart_items c where c.user_id=buyer) is distinct from previous_cart
    then raise exception 'Buyer release, cart or replay failed'; end if;
  begin
    perform public.claim_payment_session(buyer,pending_id);
    raise exception using errcode='Z4202';
  exception when sqlstate 'P0001' then if sqlerrm<>'E3_ORDER_NOT_PAYABLE' then raise; end if; end;

  select p.id,p.stock,p.reserved_stock,r.quantity into strict product,stock_before,held_before,units
    from public.e3_inventory_reservations r join public.products p on p.id=r.product_id where r.order_id=paid_id;
  begin
    perform public.review_fulfillment_v1(operator_id,operator_sid,'ADM-SHIP',paid_id);
    if public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-REQUEST',paid_id)->>'outcome' is distinct from 'fulfillment_conflict'
      then raise exception 'Shipped cancellation'; end if;
    perform public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-RECEIVE',paid_id);
    if public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-REQUEST',paid_id)->>'outcome' is distinct from 'fulfillment_conflict'
      then raise exception 'Completed cancellation'; end if;
    raise exception using errcode='Z4201';
  exception when sqlstate 'Z4201' then null; end;
  response:=public.review_store_v1(buyer,buyer_sid,'SHOP-REQUEST',paid_id,jsonb_build_object('photo','/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAMCAgMCAgMDAwMEAwMEBQgFBQQEBQoHBwYIDAoMDAsKCwsNDhIQDQ4RDgsLEBYQERMUFRUVDA8XGBYUGBIUFRT/2wBDAQMEBAUEBQkFBQkUDQsNFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBT/wAARCAAQABADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD8qqKKKAP/2Q==','description','Barang yang saya pesan ternyata berbeda dengan ukuran yang saya butuhkan saat ini','reason','wrong_variant'));
  if response#>>'{data,cancellation}' is distinct from 'requested'
    or public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-REQUEST',paid_id)->'data' is distinct from response->'data'
    or public.review_fulfillment_v1(operator_id,operator_sid,'ADM-SHIP',paid_id)->>'outcome' is distinct from 'fulfillment_conflict'
    or not exists(select from public.products where id=product and stock=stock_before and reserved_stock=held_before)
    then raise exception 'Request or dispatch fence failed'; end if;
  begin
    response:=public.review_fulfillment_v1(operator_id,operator_sid,'ADM-DECLINE',paid_id);
    if response#>>'{data,cancellation}' is distinct from 'declined'
      or public.review_fulfillment_v1(operator_id,operator_sid,'ADM-APPROVE',paid_id)->>'outcome' is distinct from 'fulfillment_conflict'
      or public.review_fulfillment_v1(operator_id,operator_sid,'ADM-SHIP',paid_id)#>>'{data,status}' is distinct from 'shipped'
      or not exists(select from public.products where id=product and stock=stock_before and reserved_stock=held_before)
      then raise exception 'Decline, inventory or dispatch failed'; end if;
    raise exception using errcode='Z4201';
  exception when sqlstate 'Z4201' then null; end;
  begin
    update public.orders set fulfillment_review=true where id=paid_id;
    if public.review_fulfillment_v1(operator_id,operator_sid,'ADM-APPROVE',paid_id)->>'outcome' is distinct from 'fulfillment_conflict'
      then raise exception 'Review flag bypass'; end if;
    raise exception using errcode='Z4201';
  exception when sqlstate 'Z4201' then null; end;

  response:=public.review_fulfillment_v1(operator_id,operator_sid,'ADM-APPROVE',paid_id);
  if response#>>'{data,cancellation}' is distinct from 'restocked'
    or public.review_fulfillment_v1(operator_id,operator_sid,'ADM-APPROVE',paid_id)->'data' is distinct from response->'data'
    or public.review_fulfillment_v1(operator_id,operator_sid,'ADM-DECLINE',paid_id)->>'outcome' is distinct from 'fulfillment_conflict'
    or public.review_fulfillment_v1(operator_id,operator_sid,'ADM-SHIP',paid_id)->>'outcome' is distinct from 'fulfillment_conflict'
    or public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-FULFILLMENT',paid_id)->'data' is distinct from response->'data'
    then raise exception 'Approval replay or shipping bypass'; end if;
  select * into strict event from public.e3_payment_events where order_id=paid_id and result='applied';
  perform public.apply_verified_payment_v2(paid_id,repeat('d',64),event.provider_transaction_id,
    'settlement',event.gross_amount,'accept','IDR','sandbox',false);
  if not exists(select from public.orders where id=paid_id and status='cancelled' and payment_status='paid')
    or not exists(select from public.invoices where order_id=paid_id and status='paid')
    or not exists(select from review_local.cancellations where order_id=paid_id and refund_required)
    or exists(select from review_local.cancellations where order_id=pending_id and refund_required)
    or not exists(select from public.products where id=product and stock=stock_before+units and reserved_stock=held_before)
    or (select count(*) from review_local.cancellation_lines where order_id=paid_id)<>1
    or (select count(*) from review_local.order_updates where order_id=paid_id and kind in ('requested','cancelled'))<>2
    or (select count(*) from review_local.order_updates where order_id=pending_id and kind='cancelled')<>1
    then raise exception 'Refund, payment replay or stock duplication'; end if;
  foreach product in array array[paid_id,pending_id] loop
    snapshot:=public.admin_orders_read_v1(operator_id,operator_sid,'ADM-ORDER-D',product,null,null,null,null);
    if snapshot#>>'{data,status_kind}' is distinct from 'cancelled' then raise exception 'Admin projection mismatch'; end if;
  end loop;
  delete from auth.sessions where id=buyer_sid;
  if public.review_fulfillment_v1(buyer,buyer_sid,'SHOP-CANCEL',pending_id)->>'outcome' is distinct from 'auth_required'
    then raise exception 'Revoked replay'; end if;
end $$;
rollback;
