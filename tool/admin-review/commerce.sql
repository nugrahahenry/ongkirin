-- Local A5 only. No client can classify a buyer or supply city codes.
begin;
do $$ begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null then
    raise exception 'A5 socket required';
  end if;
end $$;

-- Reviewed, order-time evidence, never derived from addresses or current product
-- categories. NULL means unknown. Empty categories means reviewed, none eligible.
create table if not exists review_local.order_evidence (
  order_id uuid primary key references ongkirin_admin.demo_order_cohort(order_id),
  origin_city text check(origin_city ~ '^[0-9]{4}$'),
  destination_city text check(destination_city ~ '^[0-9]{4}$'),
  seller_at_purchase boolean,
  restock_categories uuid[] check(array_position(restock_categories,null) is null),
  check ((origin_city is null) = (destination_city is null))
);
alter table review_local.order_evidence enable row level security;
alter table review_local.order_evidence add column if not exists location_pair_checked boolean not null default false;
revoke all on review_local.order_evidence from public,anon,authenticated,service_role;

-- E3 inserts the request after its line items and while product, address
-- and store rows are still locked. Never consult mutable categories on read.
create or replace function review_local.capture_order()
returns trigger language plpgsql security invoker set search_path='' as $$
declare
  source record;
  categories uuid[];
  city_from text;
  city_to text;
begin
  select o.created_at,o.origin_id,o.destination_id,enrolled.batch,
    (s.rajaongkir_location_id=o.origin_id and a.rajaongkir_location_id=o.destination_id
      and q.snapshot->>'origin_id'=o.origin_id::text
      and q.snapshot->>'destination_id'=o.destination_id::text) is true as checked
  into source
  from public.orders o
  join review_local.store_scope enrolled on enrolled.store_id=o.store_id
  join public.stores s on s.id=o.store_id and s.is_active and s.is_demo
  join ongkirin_admin.approved_demo_stores approved on approved.store_id=s.id
    and approved.approved_address_line=s.address_line
  join public.e3_checkout_quotes q on q.id=new.quote_id and q.user_id=o.user_id
    and q.store_id=o.store_id and q.request_hash=new.request_hash
  left join public.addresses a on a.id=q.address_id and a.user_id=o.user_id
  where o.id=new.order_id and o.user_id=new.user_id and o.checkout_version=2;
  if not found then return new; end if;

  insert into ongkirin_admin.demo_order_cohort(order_id,fixture_run) values(new.order_id,source.batch);
  select case when count(*)>0 and bool_and(rule.category_id is not null) then
    coalesce(array_agg(distinct rule.category_id order by rule.category_id)
      filter(where rule.restock),'{}'::uuid[]) end into categories
  from public.order_items line
  left join public.products p on p.id=line.product_id and p.sku=line.sku_snapshot
  left join review_local.category_rules rule on rule.category_id=p.category_id
  where line.order_id=new.order_id;

  if source.checked then
    select src.city_code,dst.city_code into city_from,city_to
    from review_local.city_reference src cross join review_local.city_reference dst
    where src.location_id=source.origin_id and dst.location_id=source.destination_id
      and not src.disputed and not dst.disputed;
  end if;
  insert into review_local.order_evidence(order_id,location_pair_checked,seller_at_purchase,restock_categories,
    origin_city,destination_city)
    values(new.order_id,source.checked,review_local.seller_at(new.user_id,source.created_at),categories,
      city_from,city_to);
  return new;
exception when others then
  -- Never fail the payment path or leak the order in logs on analytics failure.
  raise warning 'A5_ORDER_CAPTURE_FAILED [%]',sqlstate;
  return new;
end $$;
revoke all on function review_local.capture_order() from public,anon,authenticated,service_role;
create or replace trigger a5_capture_order after insert on public.e3_checkout_requests
  for each row execute function review_local.capture_order();

-- A run filter isolates the rolled-back exercise. Only the private reader can
-- call this for the store. Dates are half-open UTC days like the A5 sales report.
create or replace function review_local.commerce_rollup(first_day date, through_day date, run_id uuid)
returns jsonb language sql stable security invoker set search_path='' as $$
  with bounds as (
    select first_day::timestamp at time zone 'UTC' as start_at,
           through_day::timestamp at time zone 'UTC' as cutoff
  ), paid as materialized (
    select o.id,o.user_id,ev.paid_at,o.courier_code,
      src.city_code origin_city,dst.city_code destination_city,
      coalesce(a.seller_at_purchase,review_local.seller_at(o.user_id,o.created_at)) seller_at_purchase,
      a.restock_categories,
      ((a.origin_city is null or (a.origin_city=src.city_code and a.destination_city=dst.city_code))
        and q.snapshot->>'origin_id'=o.origin_id::text and q.snapshot->>'destination_id'=o.destination_id::text
        and q.snapshot#>>'{courier,code}'=o.courier_code) as matches_quote
    from ongkirin_admin.demo_order_cohort c
    join public.e3_checkout_requests r on r.order_id=c.order_id
    join public.orders o on o.id=r.order_id and o.user_id=r.user_id and o.checkout_version=2
    join review_local.store_scope scope on scope.store_id=o.store_id and scope.batch=c.fixture_run
    left join public.e3_checkout_quotes q on q.id=r.quote_id and q.user_id=r.user_id
    left join review_local.order_evidence a on a.order_id=o.id
    left join review_local.city_reference src on a.location_pair_checked and src.location_id=o.origin_id and not src.disputed
    left join review_local.city_reference dst on a.location_pair_checked and dst.location_id=o.destination_id and not dst.disputed
    join public.e3_payment_sessions s on s.order_id=o.id and s.merchant_order_id=o.invoice_number
    join public.payments p on p.order_id=o.id and p.provider='midtrans' and p.status='paid'
      and p.transaction_id=s.provider_transaction_id
    cross join lateral (
      select min(e.processed_at) paid_at from public.e3_payment_events e
      where e.order_id=o.id and e.provider_transaction_id=s.provider_transaction_id
        and e.observed_status=s.provider_status and e.result='applied' and e.gross_amount=o.total
    ) ev
    cross join bounds b
    where (run_id is null or c.fixture_run=run_id)
      and o.payment_status='paid' and not o.fulfillment_review
      and o.status in ('pending','paid','processing','shipped','completed')
      and o.total>0 and o.total=o.subtotal+o.shipping_cost
      and s.state='terminal' and s.provider_status in ('capture','settlement')
      and ev.paid_at<b.cutoff
  ), routes as (
    select origin_city,destination_city,courier_code,count(*) orders,count(distinct user_id) buyers,
      bool_and(matches_quote is true and origin_city is not null and destination_city is not null
        and courier_code in ('jne','jnt','sicepat','pos','tiki','anteraja','wahana','ninja','lion','sap','ide','rex')) covered
    from paid,bounds where paid_at>=start_at
    group by origin_city,destination_city,courier_code
  ), ranked as (
    select *,row_number() over(order by orders desc,origin_city,destination_city,courier_code) pos
    from routes
  ), eligible as (
    -- First ever qualifying purchase, not the first purchase inside the chart window.
    select *,min(paid_at) over(partition by user_id) first_paid
    from paid where seller_at_purchase and cardinality(restock_categories)>0
  ), mature as (
    select f.user_id,bool_or(exists(
      select from eligible r where r.user_id=f.user_id and r.id<>f.id
        and r.paid_at>f.first_paid and r.paid_at<=f.first_paid+interval '720 hours'
        and r.restock_categories && f.restock_categories
    )) retained
    from eligible f,bounds b
    where f.paid_at=f.first_paid and f.first_paid>=b.start_at-interval '720 hours'
      and f.first_paid<b.cutoff-interval '720 hours'
    group by f.user_id
  )
  select jsonb_build_object(
    'corridors',(select case when bool_and(covered) and min(buyers)>=10 then
      jsonb_agg(jsonb_build_array(origin_city,destination_city,courier_code,orders) order by pos)
        filter(where pos<=5) end from ranked),
    'retention',(select case when count(*) filter(where retained)>=10
      and count(*) filter(where not retained)>=10
      and not exists(select from paid where seller_at_purchase is null
        or (seller_at_purchase and restock_categories is null))
      then jsonb_build_array(count(*),count(*) filter(where retained)) end from mature)
  )
$$;
revoke all on function review_local.commerce_rollup(date,date,uuid)
  from public,anon,authenticated,service_role;
do $$ begin
  if exists(select from unnest(array['review_local.capture_order()',
      'review_local.seller_at(uuid,timestamptz)','review_local.register_city(integer,text)']) f
      cross join unnest(array['anon','authenticated','service_role']) r
      where has_function_privilege(r,f,'EXECUTE'))
    or exists(select from pg_policy where polrelid='review_local.order_evidence'::regclass)
    or exists(select from unnest(array['anon','authenticated','service_role']) r
      where has_function_privilege(r,'review_local.commerce_rollup(date,date,uuid)','EXECUTE')
        or has_table_privilege(r,'review_local.order_evidence','SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
        or has_any_column_privilege(r,'review_local.order_evidence','SELECT,INSERT,UPDATE,REFERENCES'))
    then raise exception 'A5 order evidence must remain private'; end if;
end $$;
commit;
