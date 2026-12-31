-- Admin aggregates. No automatic grants to operators, no client event collection.
alter table ongkirin_admin.operator_capabilities
  drop constraint operator_capabilities_operation_check,
  add constraint operator_capabilities_operation_check check (operation in (
    'ADM-CAP','ADM-STORES','ADM-PROFILE','ADM-METRICS-P','ADM-CATALOG-L',
    'ADM-STOCK','ADM-CREATE','ADM-EDIT','ADM-ACTIVE','ADM-METRICS-O','ADM-ORDER-L','ADM-ORDER-D',
    'ADM-ANALYTICS-SYSTEM','ADM-ANALYTICS-MARKETING'
  ));

create table ongkirin_admin.timings (
  id uuid primary key default gen_random_uuid(),
  observed_at timestamptz not null default statement_timestamp(),
  source text not null check (source in ('admin','shipping')),
  outcome text not null check (outcome in ('ok','timeout','error')),
  duration_ms integer not null check (duration_ms between 0 and 120000)
);
create index admin_timings_time on ongkirin_admin.timings(observed_at);

-- Optional, pre-aggregated counters for complete UTC windows only. The reader
-- cannot supply data. A trusted offline publisher must verify cohort coverage.
create table ongkirin_admin.marketing_windows (
  through_day date not null,
  days smallint not null check (days in (7,30,90)),
  primary key(through_day,days),
  catalog integer not null, detail integer not null, cart integer not null, paid integer not null,
  essentials integer not null, gifts integer not null, bundles integer not null, restock integer not null,
  eligible integer, retained integer,
  check (catalog >= detail and detail >= cart and cart >= paid and paid >= 0),
  check (least(essentials,gifts,bundles,restock) >= 0),
  check ((eligible is null and retained is null) or
    (eligible is not null and retained is not null and retained >= 0 and eligible >= retained))
);
-- Only approved, k-safe city-level summaries. No free text or addresses.
create table ongkirin_admin.courier_windows (
  through_day date not null, days smallint not null check(days in (7,30,90)),
  origin text not null check(origin ~ '^[0-9]{4}$'),
  destination text not null check(destination ~ '^[0-9]{4}$'),
  courier text not null check(courier in ('jne','jnt','sicepat','pos','tiki','anteraja','wahana','ninja','lion','sap','ide','rex')),
  orders integer not null check(orders>=contributors),
  contributors integer not null check(contributors>0),
  primary key(through_day,days,origin,destination,courier)
);
alter table ongkirin_admin.courier_windows enable row level security;
revoke all on ongkirin_admin.courier_windows from public,anon,authenticated,service_role;
alter table ongkirin_admin.timings enable row level security;
alter table ongkirin_admin.marketing_windows enable row level security;
revoke all on ongkirin_admin.timings,ongkirin_admin.marketing_windows from public,anon,authenticated,service_role;

create function ongkirin_admin.record_timing_v1(p_ms integer, p_outcome text)
returns void language sql security definer set search_path=''
as $$
  insert into ongkirin_admin.timings(source,outcome,duration_ms) values ('admin',p_outcome,p_ms);
$$;
create function public.admin_timing_v1(p_ms integer, p_outcome text)
returns void language sql security invoker set search_path=''
as $$ select ongkirin_admin.record_timing_v1(p_ms,p_outcome); $$;

create function ongkirin_admin.read_analytics_v1(
  p_user_id uuid, p_session_id uuid, p_operation text, p_window_days integer
) returns jsonb language plpgsql stable security definer set search_path=''
as $$
declare
  at_time constant timestamptz := statement_timestamp();
  cutoff constant timestamptz := date_trunc('day',at_time,'UTC');
  start_at timestamptz;
  stock jsonb;
  timing jsonb;
  terminal jsonb;
  sales jsonb;
  campaigns jsonb;
  result jsonb;
begin
  if not exists (
    select from auth.sessions s join auth.users u on u.id=s.user_id
    where s.id=p_session_id and s.user_id=p_user_id
      and (s.not_after is null or s.not_after>at_time)
      and (u.banned_until is null or u.banned_until<=at_time)
  ) then return jsonb_build_object('outcome','auth_required'); end if;
  if p_operation is null or p_operation not in ('ADM-ANALYTICS-SYSTEM','ADM-ANALYTICS-MARKETING')
     or not exists (
       select from public.profiles p join auth.users u on u.id=p.id
       join ongkirin_admin.operator_capabilities c on c.operator_id=p.id
       where p.id=p_user_id and p.role='admin' and u.email_confirmed_at is not null
         and c.operation=p_operation
     ) then return jsonb_build_object('outcome','forbidden'); end if;
  if p_window_days is null or p_window_days not in (7,30,90) then
    return jsonb_build_object('outcome','invalid_request');
  end if;
  start_at := cutoff - p_window_days * interval '24 hours';

  -- Count the first applied event for the canonical transaction only. Replays,
  -- rotated attempts, mismatched totals and unresolved reviews cannot qualify.
  with scoped as (
    select o.id,o.created_at,o.subtotal,o.fulfillment_review,
      case when not o.fulfillment_review and s.state='terminal'
        and s.merchant_order_id=o.invoice_number and pay.transaction_id=s.provider_transaction_id
        and o.total=o.subtotal+o.shipping_cost and o.total>0 and ev.observed is not null then
        case when o.payment_status='paid' and pay.status='paid'
          and s.provider_status in ('capture','settlement')
          and o.status in ('pending','paid','processing','shipped','completed') then 'paid'
        when o.payment_status='expired' and pay.status='expired' and o.status='cancelled'
          and s.provider_status='expire' then 'expired' end end as terminal_kind,
      ev.observed
    from ongkirin_admin.demo_order_cohort c
    join public.e3_checkout_requests req on req.order_id=c.order_id
    join public.orders o on o.id=req.order_id and o.user_id=req.user_id and o.checkout_version=2
    left join public.e3_payment_sessions s on s.order_id=o.id
    left join public.payments pay on pay.order_id=o.id and pay.provider='midtrans'
    left join lateral (
      select min(e.processed_at) as observed from public.e3_payment_events e
      where e.order_id=o.id and e.provider_transaction_id=s.provider_transaction_id
        and e.observed_status=s.provider_status and e.result='applied' and e.gross_amount=o.total
    ) ev on true
  ), counts as (
    select count(*) filter(where fulfillment_review) as flagged,
      count(*) filter(where terminal_kind='paid' and observed>=start_at and observed<cutoff) as paid,
      count(*) filter(where terminal_kind='expired' and observed>=start_at and observed<cutoff) as expired,
      count(*) filter(where created_at>=start_at and created_at<cutoff) as started,
      count(*) filter(where created_at>=start_at and created_at<cutoff and terminal_kind='paid'
        and observed>=created_at and observed<cutoff) as converted,
      sum(subtotal) filter(where terminal_kind='paid' and observed>=start_at and observed<cutoff) as revenue
    from scoped
  ) select jsonb_build_object('fulfillment_review',flagged,'paid',paid,'expired',expired),
      jsonb_build_object('checkouts',started,'converted',converted,'sales_idr',coalesce(revenue,0),
        'paid_orders',paid)
    into terminal,sales from counts;

  if p_operation='ADM-ANALYTICS-SYSTEM' then
    select jsonb_build_object('critical_skus',case when cfg.threshold is not null and not coalesce(
        bool_or(p.reserved_stock not between 0 and p.stock),false)
        then count(*) filter(where p.is_active and p.stock-p.reserved_stock<=cfg.threshold) end,
      'reserved_skus',count(*) filter(where p.reserved_stock>0),'threshold',cfg.threshold)
      into stock from (select max(low_stock_threshold) threshold from ongkirin_admin.catalog_settings) cfg
      left join public.products p on p.is_demo group by cfg.threshold;
    -- Service samples are live (including today), distinct from closed business days.
    select jsonb_build_object(
      'admin_samples',count(*) filter(where source='admin'),
      'admin_p95_ms',round(percentile_cont(0.95) within group(order by duration_ms)
        filter(where source='admin' and outcome='ok'))::int,
      'shipping_samples',count(*) filter(where source='shipping'),
      'shipping_p95_ms',round(percentile_cont(0.95) within group(order by duration_ms)
        filter(where source='shipping' and outcome='ok'))::int,
      'shipping_timeouts',count(*) filter(where source='shipping' and outcome='timeout')
    ) into timing from ongkirin_admin.timings
      where observed_at>=at_time-p_window_days*interval '24 hours' and observed_at<at_time;
    result := stock || terminal || timing;
  else
    select jsonb_build_object(
      'funnel',case when least(paid,cart-paid,detail-cart,catalog-detail)>=10
        then jsonb_build_array(catalog,detail,cart,paid) end,
      'collections',case when least(essentials,gifts,bundles,restock)>=10
        then jsonb_build_array(essentials,gifts,bundles,restock) end,
      'retention',case when eligible is not null and retained>=10 and eligible-retained>=10
        then jsonb_build_array(eligible,retained) end
    ) into campaigns from ongkirin_admin.marketing_windows
      where through_day=(cutoff at time zone 'UTC')::date and days=p_window_days;
    result := sales || coalesce(campaigns,'{"funnel":null,"collections":null,"retention":null}'::jsonb);
    select result || jsonb_build_object('corridors',case when min(contributors)>=10 then
      jsonb_agg(jsonb_build_array(origin,destination,courier,orders) order by rank) filter (where rank<=5) end)
      into result from (
        select *,row_number() over(order by orders desc,origin,destination,courier) as rank
        from ongkirin_admin.courier_windows where through_day=(cutoff at time zone 'UTC')::date and days=p_window_days
      ) eligible_routes;
  end if;
  return jsonb_build_object('outcome','ready',
    'as_of',to_char(at_time at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'),
    'data',result || jsonb_build_object('window_days',p_window_days,
      'through_day',to_char(cutoff at time zone 'UTC','YYYY-MM-DD')));
end $$;

create function public.admin_analytics_read_v1(
  p_user_id uuid,p_session_id uuid,p_operation text,p_window_days integer
) returns jsonb language sql stable security invoker set search_path=''
as $$
  select ongkirin_admin.read_analytics_v1(p_user_id,p_session_id,p_operation,p_window_days);
$$;

revoke all on function public.admin_analytics_read_v1(uuid,uuid,text,integer),
 ongkirin_admin.read_analytics_v1(uuid,uuid,text,integer),
 public.admin_timing_v1(integer,text),ongkirin_admin.record_timing_v1(integer,text)
 from public,anon,authenticated,service_role;
grant execute on function public.admin_analytics_read_v1(uuid,uuid,text,integer),
 ongkirin_admin.read_analytics_v1(uuid,uuid,text,integer),
 public.admin_timing_v1(integer,text),ongkirin_admin.record_timing_v1(integer,text)
 to service_role;
