-- Run via psql inside A5 after an operator has opened Flutter. No persistent fixtures.
begin;
set local lock_timeout='2s';
do $$
declare
  actor uuid;
  sid uuid;
  day_utc date := (statement_timestamp() at time zone 'UTC')::date;
  health jsonb;
  sales jsonb;
  before_replay jsonb;
begin
  if inet_client_addr() is not null or to_regclass('review_local.operator') is null then
    raise exception 'Requires the local A5 database socket';
  end if;
  select id into strict actor from review_local.operator;
  select id into strict sid from auth.sessions where user_id=actor order by created_at desc limit 1;
  if has_function_privilege('authenticated','public.admin_analytics_read_v1(uuid,uuid,text,integer)','EXECUTE')
    or has_table_privilege('anon','ongkirin_admin.timings','SELECT') then
    raise exception 'Unexpected direct access';
  end if;

  delete from ongkirin_admin.timings where source='shipping';
  health := public.admin_analytics_read_v1(actor,sid,'ADM-ANALYTICS-SYSTEM',7)->'data';
  if (health @> '{"shipping_samples":0,"shipping_timeouts":0,"shipping_p95_ms":null}') is not true then
    raise exception 'Missing timings must not yield zero latency';
  end if;
  insert into ongkirin_admin.timings(source,outcome,duration_ms,observed_at)
    values ('shipping','ok',100,now()-interval '1 day'),
           ('shipping','ok',200,now()-interval '1 day'),
           ('shipping','timeout',20000,now()-interval '2 days'),
           ('shipping','error',5000,now()-interval '1 hour'),
           ('shipping','ok',50,now()-interval '8 days');
  health := public.admin_analytics_read_v1(actor,sid,'ADM-ANALYTICS-SYSTEM',7)->'data';
  if (health @> '{"shipping_samples":4,"shipping_timeouts":1,"shipping_p95_ms":195}') is not true then
    raise exception 'Latency must exclude errors, timeouts and out-of-window samples';
  end if;

  delete from ongkirin_admin.marketing_windows where through_day=day_utc and days=7;
  delete from ongkirin_admin.courier_windows where through_day=day_utc and days=7;
  insert into ongkirin_admin.marketing_windows values (day_utc,7,60,40,20,11,10,11,9,13,20,11);
  insert into ongkirin_admin.courier_windows values (day_utc,7,'3171','3273','jne',12,9);
  sales := public.admin_analytics_read_v1(actor,sid,'ADM-ANALYTICS-MARKETING',7)->'data';
  if (sales @> '{"funnel":null,"collections":null,"retention":null,"corridors":null}') is not true then
    raise exception 'Small groups or differences disclosed';
  end if;
  update ongkirin_admin.marketing_windows set paid=10,bundles=12,retained=10 where through_day=day_utc and days=7;
  update ongkirin_admin.courier_windows set contributors=10 where through_day=day_utc and days=7;
  sales := public.admin_analytics_read_v1(actor,sid,'ADM-ANALYTICS-MARKETING',7)->'data';
  if (sales @> '{"funnel":[60,40,20,10],"collections":[10,11,12,13],"retention":[20,10],"corridors":[["3171","3273","jne",12]]}') is not true then
    raise exception 'Complete groups unavailable';
  end if;
  before_replay := sales;
  insert into public.e3_payment_events(order_id,event_hash,provider_transaction_id,observed_status,gross_amount,processed_at,result)
    select e.order_id,encode(sha256(convert_to(gen_random_uuid()::text,'UTF8')),'hex'),
           e.provider_transaction_id,e.observed_status,e.gross_amount,e.processed_at,e.result
    from public.e3_payment_events e join ongkirin_admin.demo_order_cohort c on e.order_id=c.order_id
    where e.result='applied' and e.observed_status in ('capture','settlement') limit 1;
  if not found or public.admin_analytics_read_v1(actor,sid,'ADM-ANALYTICS-MARKETING',7)->'data'
       is distinct from before_replay then
    raise exception 'A5 applied payment replay is missing or counted twice';
  end if;
end $$;
rollback;
select 'PASS isolated analytics, latency, coverage and replay (rollback)';
