-- A5 only. Installed by the loopback launcher, never included in hosted migrations.
begin;
do $$ begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null then
    raise exception 'A5 socket required';
  end if;
end $$;

create table if not exists review_local.visits (
  id uuid primary key default gen_random_uuid(),
  day date not null,
  catalog boolean not null default false,
  detail boolean not null default false,
  added boolean not null default false,
  collections text[] not null default '{}',
  check ((not added or detail) and (not detail or catalog))
);
create index if not exists visits_day on review_local.visits(day);

-- The short-lived private bridge is never returned to the caller or stored with counters.
create table if not exists review_local.visit_keys (
  session_id uuid not null,
  day date not null,
  visit uuid unique not null references review_local.visits on delete cascade,
  product uuid, initial_qty integer,
  primary key(day,session_id)
);
create table if not exists review_local.visit_cart (
  visit uuid primary key references review_local.visits on delete cascade,
  generation uuid not null unique,
  added_at timestamptz not null
);
create table if not exists review_local.scenario_report (
  singleton boolean primary key default true check(singleton),
  summary jsonb not null
);
alter table review_local.visits enable row level security;
alter table review_local.visit_keys enable row level security;
alter table review_local.visit_cart enable row level security;
alter table review_local.scenario_report enable row level security;
revoke all on review_local.visits,review_local.visit_keys,review_local.visit_cart,
  review_local.scenario_report from public,anon,authenticated,service_role;

-- Keep only one row per Auth session per UTC day. Events never contain a
-- caller-supplied ID for a user, journey, cart, order, timestamp or payment.
create or replace function review_local.observe(
  buyer uuid, sid uuid, kind text, sku_id uuid, slug text
) returns void language plpgsql security definer set search_path='' as $$
declare
  today date := (statement_timestamp() at time zone 'UTC')::date;
  link review_local.visit_keys;
  visit_id uuid;
  qty integer;
  gen uuid;
begin
  if kind='COLLECTION' and (slug is null or slug not in
    ('seller-essentials','koleksi-hadiah','bundling-pilihan','saatnya-restock')) then return; end if;
  perform pg_advisory_xact_lock(hashtextextended(sid::text, 53));
  if kind in ('DETAIL','CART') then
    if not exists(select from public.products where id=sku_id and is_demo and is_active) then return; end if;
    select c.quantity,c.checkout_generation into qty,gen from public.cart_items c
      where c.product_id=sku_id and c.user_id=buyer;
  end if;
  select * into link from review_local.visit_keys where day=today and session_id=sid;
  if not found then
    if kind not in ('CATALOG','COLLECTION') then return; end if;
    insert into review_local.visits(day) values(today) returning id into visit_id;
    insert into review_local.visit_keys(session_id,day,visit) values(sid,today,visit_id) returning * into link;
  end if;
  if kind='CATALOG' then
    update review_local.visits set catalog=true where id=link.visit and not catalog;
  elsif kind='COLLECTION' then
    update review_local.visits set collections=array_append(collections,slug)
      where id=link.visit and not slug=any(collections);
  elsif kind='DETAIL' then
    update review_local.visits set detail=true where id=link.visit and catalog and not added;
    if found and link.product is distinct from sku_id then
      update review_local.visit_keys set product=sku_id,initial_qty=coalesce(qty,0) where visit=link.visit;
    end if;
  elsif kind='CART' and link.product=sku_id and qty>link.initial_qty then
    insert into review_local.visit_cart(visit,generation,added_at)
      values(link.visit,gen,transaction_timestamp()) on conflict do nothing;
    if found then update review_local.visits set added=true where id=link.visit; end if;
  end if;
end $$;

create or replace function review_local.record_visit(
  p_user_id uuid,p_session_id uuid,p_operation text,p_product uuid,p_collection text
) returns jsonb language plpgsql security definer set search_path='' as $$
begin
  if not exists(select from auth.sessions s join auth.users u on s.user_id=u.id
    where s.id=p_session_id and s.user_id=p_user_id and u.email_confirmed_at is not null
      and (s.not_after is null or s.not_after>now()) and (u.banned_until is null or u.banned_until<=now()))
    then return '{"outcome":"auth_required"}'; end if;
  if not exists(select from public.profiles where id=p_user_id and role='user')
    then return '{"outcome":"forbidden"}'; end if;
  if (case p_operation
    when 'CATALOG' then p_product is null and p_collection is null
    when 'DETAIL' then p_product is not null and p_collection is null
    when 'CART' then p_product is not null and p_collection is null
    when 'COLLECTION' then p_product is null and p_collection in
      ('seller-essentials','koleksi-hadiah','bundling-pilihan','saatnya-restock')
    else false end) is not true then return '{"outcome":"invalid_request"}'; end if;
  perform review_local.observe(p_user_id,p_session_id,p_operation,p_product,p_collection);
  return jsonb_build_object('outcome','ready','as_of',
    to_char(statement_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'),
    'data','{"received":true}'::jsonb);
end $$;

create or replace function review_local.rollup(first_day date, through_day date)
returns jsonb language sql stable security definer set search_path='' as $$
  with scoped as (
    select * from review_local.visits where day>=first_day and day<through_day
  ), attributed as (
    -- One verified payment can belong to only one journey, even for a multi-line cart.
    select distinct on (o.id) v.visit
    from scoped x join review_local.visit_cart v on v.visit=x.id
    join public.e3_cart_claims c on c.checkout_generation=v.generation and c.resolution='consumed'
    join ongkirin_admin.demo_order_cohort cohort on cohort.order_id=c.order_id
    join public.orders o on o.id=c.order_id and o.checkout_version=2
    join public.e3_checkout_requests r on r.order_id=o.id and r.user_id=o.user_id
    join public.e3_payment_sessions s on s.order_id=o.id and s.merchant_order_id=o.invoice_number
    join public.payments p on p.order_id=o.id and p.provider='midtrans' and p.status='paid'
      and p.transaction_id=s.provider_transaction_id
    where o.status in ('pending','paid','processing','shipped','completed')
      and o.payment_status='paid' and not o.fulfillment_review
      and o.total>0 and o.total=o.subtotal+o.shipping_cost
      and s.state='terminal' and s.provider_status in ('capture','settlement')
      and o.created_at>=v.added_at and o.created_at < ((x.day+1)::timestamp at time zone 'UTC')
      and exists(select from public.e3_payment_events e
        where e.order_id=o.id and e.provider_transaction_id=s.provider_transaction_id
          and e.observed_status=s.provider_status and e.result='applied' and e.gross_amount=o.total
          and e.processed_at>=o.created_at and e.processed_at<((x.day+1)::timestamp at time zone 'UTC'))
    order by o.id,v.added_at desc,v.visit
  ), counts as (
    select count(*) filter(where catalog) n1,count(*) filter(where detail) n2,
      count(*) filter(where added) n3,count(*) filter(where added and id in (select visit from attributed)) n4,
      count(*) filter(where 'seller-essentials'=any(collections)) a,
      count(*) filter(where 'koleksi-hadiah'=any(collections)) b,
      count(*) filter(where 'bundling-pilihan'=any(collections)) c,
      count(*) filter(where 'saatnya-restock'=any(collections)) d
    from scoped
  )
  select jsonb_build_object(
    'funnel',case when least(n1-n2,n2-n3,n3-n4,n4)>=10 then jsonb_build_array(n1,n2,n3,n4) end,
    'collections',case when least(a,b,c,d)>=10 then jsonb_build_array(a,b,c,d) end
  ) from counts;
$$;

-- The existing A5 reader checks the admin session, marketing capability, scope
-- and interval before either the live summary or the separate exercise can be read.
create or replace function review_local.read_report(
  p_user_id uuid,p_session_id uuid,p_operation text,p_window_days integer
) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
  result jsonb;
  until_day date;
  summary jsonb;
begin
  result := ongkirin_admin.read_analytics_v1(p_user_id,p_session_id,p_operation,p_window_days);
  if result->>'outcome'='ready' and p_operation='ADM-ANALYTICS-MARKETING' then
    until_day := (result#>>'{data,through_day}')::date;
    summary := review_local.rollup(until_day-p_window_days,until_day);
    -- Do not fall back to stale precomputed windows when evidence is incomplete.
    result := jsonb_set(result,'{data}',result->'data'||jsonb_strip_nulls(summary)||
      review_local.commerce_rollup(until_day-p_window_days,until_day,null)||
      jsonb_build_object('scenario',(select s.summary from review_local.scenario_report s where singleton)));
  end if;
  return result;
end $$;

create or replace function public.review_visit_v1(p_user_id uuid,p_session_id uuid,
  p_operation text,p_product uuid,p_collection text) returns jsonb
language sql security invoker set search_path='' as $$
  select review_local.record_visit(p_user_id,p_session_id,p_operation,p_product,p_collection)
$$;
create or replace function public.review_report_v1(p_user_id uuid,p_session_id uuid,
  p_operation text,p_window_days integer) returns jsonb
language sql stable security invoker set search_path='' as $$
  select review_local.read_report(p_user_id,p_session_id,p_operation,p_window_days)
$$;
revoke all on function review_local.observe(uuid,uuid,text,uuid,text),review_local.rollup(date,date),
  review_local.record_visit(uuid,uuid,text,uuid,text),review_local.read_report(uuid,uuid,text,integer),
  public.review_visit_v1(uuid,uuid,text,uuid,text),public.review_report_v1(uuid,uuid,text,integer)
  from public,anon,authenticated,service_role;
grant usage on schema review_local to service_role;
grant execute on function review_local.record_visit(uuid,uuid,text,uuid,text),
  review_local.read_report(uuid,uuid,text,integer),
  public.review_visit_v1(uuid,uuid,text,uuid,text),public.review_report_v1(uuid,uuid,text,integer)
  to service_role;
delete from review_local.visit_keys where day<(now() at time zone 'UTC')::date;
delete from review_local.visits where day<(now() at time zone 'UTC')::date-90;
do $$
begin
  if exists (
    select from pg_class c where c.relnamespace='review_local'::regnamespace
      and c.relname in ('visits','visit_keys','visit_cart','scenario_report')
      and (not c.relrowsecurity or exists(select from pg_policy p where p.polrelid=c.oid)
        or exists(select from unnest(array['anon','authenticated','service_role']) r
          where has_table_privilege(r,c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
            or has_any_column_privilege(r,c.oid,'SELECT,INSERT,UPDATE,REFERENCES')))
  ) or exists (
    select from pg_proc p where p.oid in (
      'public.review_visit_v1(uuid,uuid,text,uuid,text)'::regprocedure,
      'public.review_report_v1(uuid,uuid,text,integer)'::regprocedure)
    and (p.prosecdef or has_function_privilege('anon',p.oid,'EXECUTE')
      or has_function_privilege('authenticated',p.oid,'EXECUTE')
      or not has_function_privilege('service_role',p.oid,'EXECUTE'))
  ) then raise exception 'Unexpected A5 marketing access'; end if;
end $$;
commit;
