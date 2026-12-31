-- Local A5 only. A cancellation is not a payment reversal.
begin;
do $$ begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null then
    raise exception 'A5 socket required';
  end if;
end $$;

-- The timestamp is the only extra consumer projection. Existing owner-only
-- SELECT policies apply. Neither client role can set it.
alter table public.orders add column if not exists local_cancelled_at timestamptz;
do $$ begin
  if exists(select from unnest(array['anon','authenticated']) r where
    has_column_privilege(r,'public.orders','local_cancelled_at','INSERT,UPDATE'))
  then raise exception 'Unsafe order write grants'; end if;
end $$;

create table if not exists review_local.cancellations (
  order_id uuid primary key references public.orders(id),
  requested_at timestamptz,
  requested_by uuid,
  outcome text not null check(outcome in ('requested','declined','restocked','released')),
  decided_at timestamptz,
  decided_by uuid,
  check ((outcome='released')=(requested_at is null)),
  check ((requested_by is null)=(requested_at is null)),
  check ((outcome='requested')=(decided_at is null)),
  check ((decided_by is null)=(decided_at is null)),
  check (decided_at >= requested_at and decided_by <> requested_by)
);
-- Follow-up queue. No row is marked as refunded by this workflow.
alter table review_local.cancellations add column if not exists refund_required boolean
  generated always as (outcome='restocked') stored;
create table if not exists review_local.cancellation_lines (
  order_id uuid not null references review_local.cancellations(order_id),
  product_id uuid not null references public.products(id),
  quantity integer not null check(quantity>0),
  stock_before integer not null,
  reserved_before integer not null,
  primary key(order_id,product_id)
);
alter table review_local.cancellations enable row level security;
alter table review_local.cancellation_lines enable row level security;
revoke all on review_local.cancellations,review_local.cancellation_lines
  from public,anon,authenticated,service_role;

-- Only dispatch_request can call this, after locking the order, checking
-- actor, cohort and exact line/claim/reservation and payment evidence.
create or replace function review_local.cancel_order(
  target uuid, actor uuid, op text, paid boolean
) returns void language plpgsql security invoker set search_path='' as $$
declare
  decision review_local.cancellations;
  line record;
  at_time timestamptz;
begin
  select * into decision from review_local.cancellations where order_id=target for update;
  if op='SHOP-REQUEST' and paid then
    if not exists(select from review_local.evidence where order_id=target and purpose='cancel')
      then raise exception using errcode='Z4100'; end if;
    if decision.order_id is null then
      insert into review_local.cancellations(order_id,requested_at,requested_by,outcome)
        values(target,clock_timestamp(),actor,'requested');
    elsif decision.requested_by is distinct from actor or decision.outcome<>'requested' then
      raise exception using errcode='Z4100';
    end if;
    return;
  end if;
  if paid then
    if op not in ('ADM-APPROVE','ADM-DECLINE') or decision.requested_by is distinct from
      (select user_id from public.orders where id=target) then raise exception using errcode='Z4100'; end if;
    if op='ADM-DECLINE' and decision.outcome='declined' and decision.decided_by=actor then return; end if;
    if decision.outcome is distinct from 'requested' then raise exception using errcode='Z4100'; end if;
    if op='ADM-DECLINE' then
      update review_local.cancellations set decided_by=actor,decided_at=clock_timestamp(),outcome='declined'
        where order_id=target;
      return;
    end if;
  elsif op not in ('ADM-CANCEL','SHOP-CANCEL') or decision.order_id is not null then
    raise exception using errcode='Z4100';
  end if;

  -- Stable product lock order. Refuse inventory drift instead of silently
  -- consuming units reserved for another checkout.
  perform p.id from public.products p join public.e3_inventory_reservations r on r.product_id=p.id
    where r.order_id=target order by p.id for update of p;
  at_time:=clock_timestamp();
  if paid then
    update review_local.cancellations set decided_by=actor,decided_at=at_time,outcome='restocked'
      where order_id=target;
  else
    insert into review_local.cancellations(order_id,outcome,decided_by,decided_at)
      values(target,'released',actor,at_time);
  end if;
  for line in
    select p.id,p.is_demo,p.stock,p.reserved_stock,r.quantity from public.e3_inventory_reservations r
    join public.products p on p.id=r.product_id where r.order_id=target order by p.id
  loop
    if line.is_demo is not true or line.reserved_stock<>(
        select coalesce(sum(quantity),0) from public.e3_inventory_reservations
        where product_id=line.id and status='held')
      or (paid and line.stock::bigint+line.quantity>2147483647)
      then raise exception using errcode='Z4100'; end if;
    insert into review_local.cancellation_lines values(target,line.id,line.quantity,line.stock,line.reserved_stock);
    update public.products set stock=stock+case when paid then line.quantity else 0 end,
      reserved_stock=reserved_stock-case when paid then 0 else line.quantity end, updated_at=at_time
      where id=line.id;
  end loop;
  if not found then raise exception using errcode='Z4100'; end if;
  if not paid then
    update public.e3_inventory_reservations set status='released',resolved_at=at_time where order_id=target;
    update public.e3_cart_claims set resolution='released' where order_id=target;
    update public.e3_checkout_requests set active_cart_claim=false where order_id=target;
    update public.e3_payment_sessions set state='terminal',updated_at=at_time where order_id=target;
    update public.invoices set status='cancelled' where order_id=target and status='unpaid';
    if not found then raise exception using errcode='Z4100'; end if;
  end if;
  -- Paid invoice, capture, consumed claims and reservations remain historical
  -- facts. The separate return ledger is the compensating stock movement.
  update public.orders set status='cancelled',local_cancelled_at=at_time,updated_at=at_time where id=target;
  if paid then perform review_local.credit_order(target,'cancel'); end if;
end $$;
revoke all on function review_local.cancel_order(uuid,uuid,text,boolean) from public,anon,authenticated,service_role;
commit;
