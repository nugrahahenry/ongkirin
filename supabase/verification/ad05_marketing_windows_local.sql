-- Optional A5 socket regression. Requires an active Admin session and no retained visits.
-- Run with ON_ERROR_STOP. It will not change a populated store.
begin;
set local lock_timeout='2s';
do $$
declare
  actor uuid;
  sid uuid;
  today date := (statement_timestamp() at time zone 'UTC')::date;
  d jsonb;
  snapshot jsonb;
begin
  if inet_client_addr() is not null or to_regclass('review_local.operator') is null then raise exception 'Local only'; end if;
  select id into strict actor from review_local.operator;
  select id into strict sid from auth.sessions where user_id=actor order by created_at desc limit 1;
  if exists(select from review_local.visits) then raise exception 'Needs an isolated empty test cohort'; end if;
  snapshot := public.review_report_v1(actor,sid,'ADM-ANALYTICS-MARKETING',30)->'data';
  if snapshot->'collections' is distinct from 'null'::jsonb then raise exception 'Unexpected live rows'; end if;
  insert into review_local.visits(day,collections)
    select today-8,array['seller-essentials','koleksi-hadiah','bundling-pilihan','saatnya-restock']
    from generate_series(1,9);
  d := public.review_report_v1(actor,sid,'ADM-ANALYTICS-MARKETING',30)->'data';
  if d->'collections' is distinct from 'null'::jsonb then raise exception 'Below threshold'; end if;
  insert into review_local.visits(day,collections)
    values(today-8,array['seller-essentials','koleksi-hadiah','bundling-pilihan','saatnya-restock']),
          (today,array['seller-essentials']);
  d := public.review_report_v1(actor,sid,'ADM-ANALYTICS-MARKETING',30)->'data';
  if d->'collections' is distinct from '[10,10,10,10]'::jsonb
    or d->'scenario' is distinct from snapshot->'scenario'
    or d->'sales_idr' is distinct from snapshot->'sales_idr'
    or public.review_report_v1(actor,sid,'ADM-ANALYTICS-MARKETING',7)#>'{data,collections}' is distinct from 'null'::jsonb
    then raise exception 'Unexpected report window'; end if;
end $$;
rollback;
select 'PASS 9 suppressed, 10 counted, D-8 included only at 30d, current day excluded, no mixing';
select count(*) as visits_after_rollback from review_local.visits;
select count(*) as original_orders from public.orders;
