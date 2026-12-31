-- Socket-only A5 extension. No carrier, payment provider or refund call.
begin;
do $$ begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null then
    raise exception 'A5 socket required';
  end if;
end $$;

create table if not exists review_local.shipping_operators (
  operator_id uuid primary key references review_local.operator(id) on delete cascade
);
create table if not exists review_local.fulfillment_events (
  order_id uuid not null references public.orders(id),
  action text not null check (action in ('ship','receive')),
  actor uuid not null,
  occurred_at timestamptz not null default clock_timestamp(),
  primary key (order_id,action)
);
alter table review_local.shipping_operators enable row level security;
alter table review_local.fulfillment_events enable row level security;
revoke all on review_local.shipping_operators, review_local.fulfillment_events
  from public, anon, authenticated, service_role;

create table if not exists review_local.waybills (
  order_id uuid primary key references public.orders(id),
  courier text not null,
  awb text not null check (awb ~ '^[A-Z0-9][A-Z0-9-]{2,38}[A-Z0-9]$'),
  actor uuid not null,
  recorded_at timestamptz not null default clock_timestamp(),
  at_dispatch boolean not null,
  unique (courier,awb)
);
alter table review_local.waybills enable row level security;
revoke all on review_local.waybills from public,anon,authenticated,service_role;

create or replace function review_local.fulfillment_auth(p_user_id uuid,p_session_id uuid,p_staff boolean)
returns text language plpgsql security definer set search_path='' as $$
begin
  perform 1 from auth.sessions s join auth.users u on u.id=s.user_id
    where s.id=p_session_id and s.user_id=p_user_id and u.email_confirmed_at is not null
      and (s.not_after is null or s.not_after>now()) and (u.banned_until is null or u.banned_until<=now())
    for share of s,u;
  if not found then return 'auth_required'; end if;
  if p_staff then
    perform 1 from public.profiles p
      join review_local.shipping_operators a on a.operator_id=p.id
      join ongkirin_admin.operator_capabilities c on c.operator_id=p.id and c.operation='ADM-ORDER-D'
      where p.id=p_user_id and p.role='admin' for share of p,a,c;
  else
    perform 1 from public.profiles where id=p_user_id and role='user' for share;
  end if;
  if not found then return 'forbidden'; end if;

  return null;
end $$;
revoke all on function review_local.fulfillment_auth(uuid,uuid,boolean) from public,anon,authenticated,service_role;

create or replace function review_local.dispatch_request(
  p_user_id uuid, p_session_id uuid, p_operation text, p_order_id uuid, p_awb text
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
  staff boolean := p_operation in ('ADM-FULFILLMENT','ADM-SHIP','ADM-RESI','ADM-CANCEL','ADM-APPROVE','ADM-DECLINE');
  reading boolean := p_operation in ('ADM-FULFILLMENT','SHOP-FULFILLMENT');
  cancelling boolean := p_operation in ('ADM-CANCEL','SHOP-CANCEL','SHOP-REQUEST','ADM-APPROVE','ADM-DECLINE');
  paid boolean;
  pristine boolean;
  session_row public.e3_payment_sessions;
  decision review_local.cancellations;
  denial text;
  waybill review_local.waybills;
  paid_at timestamptz;
  first_dispatch boolean := false;
  item public.orders;
  sent timestamptz;
  received timestamptz;
  conflict constant jsonb := '{"outcome":"fulfillment_conflict"}';
begin
  if p_order_id is null or p_operation is null or
    (not staff and p_operation not in ('SHOP-FULFILLMENT','SHOP-RECEIVE','SHOP-CANCEL','SHOP-REQUEST'))
    then return '{"outcome":"invalid_request"}'; end if;

  denial:=review_local.fulfillment_auth(p_user_id,p_session_id,staff);
  if denial is not null then return jsonb_build_object('outcome',denial); end if;
  if p_awb is not null and (p_operation not in ('ADM-SHIP','ADM-RESI') or
       p_awb !~ '^[A-Z0-9][A-Z0-9-]{2,38}[A-Z0-9]$')
    or (p_operation='ADM-RESI' and p_awb is null)
    then return '{"outcome":"invalid_request"}'; end if;

  -- Only enrolled E3 checkouts from the local store batch. A store flag alone
  -- cannot authorize an order. Serialize with reconciliation and other clicks.
  select o.* into item from public.orders o
    join ongkirin_admin.demo_order_cohort c on c.order_id=o.id
    join review_local.store_scope sc on sc.store_id=o.store_id and sc.batch=c.fixture_run
    join public.stores st on st.id=o.store_id and st.is_demo
    join review_local.order_evidence a on a.order_id=o.id
    join public.e3_checkout_requests q on q.order_id=o.id and q.user_id=o.user_id
    where o.id=p_order_id and o.checkout_version=2
      and ((staff and o.user_id<>p_user_id) or (not staff and o.user_id=p_user_id))
    for update of o for share of c,sc,st,a,q;
  if not found then return '{"outcome":"not_found"}'; end if;
  if item.fulfillment_review is not false or (item.total>0 and item.total=item.subtotal+item.shipping_cost) is not true
    then return conflict; end if;
  select * into session_row from public.e3_payment_sessions where order_id=item.id
    and merchant_order_id=item.invoice_number for update;
  if not found then return conflict; end if;
  select * into decision from review_local.cancellations where order_id=item.id;
  paid:=item.payment_status='paid';
  if item.status='cancelled' then
    if item.local_cancelled_at is null then return '{"outcome":"not_found"}'; end if;
    if decision.decided_at is distinct from item.local_cancelled_at or session_row.state<>'terminal'
      or decision.outcome<>(case when paid then 'restocked' else 'released' end)
      or (not reading and (decision.decided_by is distinct from p_user_id or
        (paid and p_operation<>'ADM-APPROVE') or (not paid and p_operation not in ('ADM-CANCEL','SHOP-CANCEL'))))
      then return conflict; end if;
  elsif item.local_cancelled_at is not null or decision.outcome in ('released','restocked')
    or (decision.order_id is not null and not paid)
    or (paid and item.status not in ('processing','shipped','completed'))
    or (not paid and (item.status<>'pending' or item.payment_status<>'pending'))
    then return conflict;
  end if;

  if paid and cancelling and not exists(select from public.invoices where order_id=item.id
    and invoice_number=item.invoice_number and status='paid') then return conflict; end if;
  if paid and not exists (
      select from public.e3_payment_sessions s
      join public.payments p on p.order_id=s.order_id and p.provider='midtrans' and p.status='paid'
        and p.transaction_id=s.provider_transaction_id
      join public.e3_payment_events e on e.order_id=s.order_id and e.result='applied'
        and e.provider_transaction_id=s.provider_transaction_id and e.observed_status=s.provider_status
        and e.gross_amount=item.total and e.processed_at is not null
      where s.order_id=item.id and s.merchant_order_id=item.invoice_number
        and s.state='terminal' and s.provider_status in ('capture','settlement')
    ) then return conflict; end if;
  if not paid and item.status='pending' then
    pristine:=session_row.state='not_started' and session_row.generation=0
      and session_row.lease_until is null and session_row.snap_token is null and session_row.redirect_url is null
      and session_row.provider_transaction_id is null and session_row.provider_status is null
      and session_row.provider_expires_at is null and session_row.next_check_at is null
      and not exists(select from public.payments where order_id=item.id)
      and not exists(select from public.e3_payment_events where order_id=item.id);
    if not pristine and not reading then return conflict; end if;
  end if;
  perform 1 from public.e3_inventory_reservations where order_id=item.id order by product_id for update;
  perform 1 from public.e3_cart_claims where order_id=item.id order by product_id for update;
  if not exists(select from public.e3_checkout_requests where order_id=item.id
        and checkout_source='cart' and active_cart_claim=(item.status='pending'))
    or not exists(select from public.order_items where order_id=item.id)
    or exists (
      select from (
        select product_id,quantity units,0 reserved,0 claimed,true ok
          from public.order_items where order_id=item.id
        union all
        select product_id,0,quantity,0,status=case when paid then 'consumed'
          when item.status='pending' then 'held' else 'released' end
          from public.e3_inventory_reservations where order_id=item.id
        union all
        select product_id,0,0,quantity,resolution=case when paid then 'consumed'
          when item.status='pending' then 'pending' else 'released' end
          from public.e3_cart_claims where order_id=item.id
      ) quantities group by product_id
      having product_id is null or not bool_and(ok) or sum(units)<=0
        or sum(units)<>sum(reserved) or sum(units)<>sum(claimed)
    ) then return conflict; end if;

  select max(occurred_at) filter(where action='ship'),
         max(occurred_at) filter(where action='receive' and actor=item.user_id)
    into sent,received from review_local.fulfillment_events where order_id=item.id;
  if (sent is not null)<>(item.status in ('shipped','completed')) or (received is not null)<>(item.status='completed')
    or received<sent then return conflict; end if;

  select min(e.processed_at) into paid_at from public.e3_payment_events e
    join public.e3_payment_sessions s on s.order_id=e.order_id
    where e.order_id=item.id and e.result='applied' and e.gross_amount=item.total
      and e.provider_transaction_id=s.provider_transaction_id and e.observed_status in ('capture','settlement');
  if paid and (paid_at is null or paid_at<item.created_at or sent<paid_at) then return conflict; end if;
  if not paid then paid_at:=null; end if;

  select * into waybill from review_local.waybills where order_id=item.id;
  if cancelling or item.status in ('pending','cancelled') then
    if (not reading and not cancelling) or item.status in ('shipped','completed') or waybill.order_id is not null
      or exists(select from review_local.fulfillment_events where order_id=item.id)
      then return conflict; end if;
    if cancelling and item.status<>'cancelled' then
      perform review_local.cancel_order(item.id,p_user_id,p_operation,paid);
      select * into decision from review_local.cancellations where order_id=item.id;
      select status into item.status from public.orders where id=item.id;
    end if;
  end if;
  if decision.outcome='requested' and p_operation in ('ADM-SHIP','ADM-RESI') then return conflict; end if;
  if p_operation='ADM-RESI' and sent is null then return conflict; end if;
  if p_awb is not null then
    if nullif(btrim(item.courier_code),'') is null
      or (waybill.awb is not null and waybill.awb<>p_awb)
      or (waybill.awb is null and (received is not null or (sent is not null and p_operation='ADM-SHIP')))
      then return conflict; end if;
  elsif p_operation='ADM-SHIP' and waybill.at_dispatch then
    return conflict;
  end if;

  -- Each irreversible action has one natural idempotency key per order.
  -- Replays return the current state even if the buyer has already confirmed.
  if p_operation='ADM-SHIP' and sent is null then
    first_dispatch:=true;
    insert into review_local.fulfillment_events(order_id,action,actor)
      values(item.id,'ship',p_user_id) returning occurred_at into sent;
    update public.orders set status='shipped',updated_at=sent where id=item.id returning status into item.status;
  elsif p_operation='SHOP-RECEIVE' and received is null then
    if item.status<>'shipped' then return conflict; end if;
    insert into review_local.fulfillment_events(order_id,action,actor)
      values(item.id,'receive',p_user_id) returning occurred_at into received;
    update public.orders set status='completed',updated_at=received where id=item.id returning status into item.status;
  end if;
  if p_awb is not null and waybill.awb is null then
    insert into review_local.waybills(order_id,courier,awb,actor,at_dispatch)
      values(item.id,lower(btrim(item.courier_code)),p_awb,p_user_id,first_dispatch)
      returning * into waybill;
  end if;
  return jsonb_build_object('outcome','ready','as_of',clock_timestamp(),'data',
    jsonb_build_object('order_id',item.id,'status',item.status,'created_at',item.created_at,
      'cancellation',case when item.status='pending' then case when pristine then 'available' else 'protected' end
        else decision.outcome end,'requested_at',decision.requested_at,'decided_at',decision.decided_at,
      'paid_at',paid_at,'shipped_at',sent,'received_at',received,'awb',waybill.awb,
      'awb_added_at',case when not waybill.at_dispatch then waybill.recorded_at end));
exception when sqlstate 'Z4100' then return conflict;
when unique_violation then
  -- Roll back the status and ship event if another order already has this waybill.
  return conflict;
end $$;

-- Preserve the original four-parameter route for existing local installs.
create or replace function review_local.fulfillment_request(
  p_user_id uuid,p_session_id uuid,p_operation text,p_order_id uuid
) returns jsonb language sql security invoker set search_path='' as $$
  select review_local.dispatch_request(p_user_id,p_session_id,p_operation,p_order_id,null)
$$;
create or replace function public.review_dispatch_v1(
  p_user_id uuid,p_session_id uuid,p_operation text,p_order_id uuid,p_awb text
) returns jsonb language sql security invoker set search_path='' as $$
  select review_local.dispatch_request(p_user_id,p_session_id,p_operation,p_order_id,p_awb)
$$;
revoke all on function review_local.dispatch_request(uuid,uuid,text,uuid,text),
  public.review_dispatch_v1(uuid,uuid,text,uuid,text) from public,anon,authenticated;
grant execute on function review_local.dispatch_request(uuid,uuid,text,uuid,text),
  public.review_dispatch_v1(uuid,uuid,text,uuid,text) to service_role;

create or replace function public.review_fulfillment_v1(
  p_user_id uuid,p_session_id uuid,p_operation text,p_order_id uuid
) returns jsonb language sql security invoker set search_path='' as $$
  select review_local.fulfillment_request(p_user_id,p_session_id,p_operation,p_order_id)
$$;
revoke all on function review_local.fulfillment_request(uuid,uuid,text,uuid),
  public.review_fulfillment_v1(uuid,uuid,text,uuid) from public,anon,authenticated;
grant execute on function review_local.fulfillment_request(uuid,uuid,text,uuid),
  public.review_fulfillment_v1(uuid,uuid,text,uuid) to service_role;
commit;
