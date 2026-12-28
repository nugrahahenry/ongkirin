-- Run after ad05_local_fixture.sql in the named disposable loopback database.
\set ON_ERROR_STOP on
begin;
do $$ begin
  if current_database() <> 'ongkirin_ad05_disposable'
    or inet_server_addr() is distinct from '127.0.0.1'::inet then
    raise exception 'A2 fixture requires the named disposable loopback database';
  end if;
end $$;

create function pg_temp.expect_a2(p_ok boolean, p_case text) returns void
language plpgsql as $$
begin
  if p_ok is distinct from true then raise exception 'A2 assertion failed: %', p_case; end if;
end;
$$;

select pg_temp.expect_a2(
  not has_function_privilege('anon', 'public.admin_catalog_read_v2(uuid,uuid,text,uuid,boolean,integer,text,uuid)', 'execute')
  and not has_function_privilege('authenticated', 'public.admin_catalog_read_v2(uuid,uuid,text,uuid,boolean,integer,text,uuid)', 'execute')
  and has_function_privilege('service_role', 'public.admin_catalog_read_v2(uuid,uuid,text,uuid,boolean,integer,text,uuid)', 'execute')
  and not has_function_privilege('authenticated', 'ongkirin_admin.read_catalog_v2(uuid,uuid,text,uuid,boolean,integer,text,uuid)', 'execute')
  and not has_table_privilege('service_role', 'ongkirin_admin.catalog_settings', 'select'),
  'RPC service only, policy setting remains private'
);

insert into auth.sessions(id, user_id) values
  ('00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000001'),
  ('00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000000002');
insert into ongkirin_admin.operator_capabilities (operator_id, operation)
values ('00000000-0000-4000-8000-000000000002', 'ADM-METRICS-P');

update public.products set reserved_stock = 2, image_url = 'https://example.invalid/omit.png'
where slug = 'ad05-local';
insert into public.products (name, slug, price, stock, is_demo, is_active)
values ('Outside demo fixture', 'aaa-not-demo', 5500, 20, false, true);

set local role service_role;
select pg_temp.expect_a2(
  public.admin_catalog_read_v2(
    '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101',
    'ADM-METRICS-P', null, null, 25, null, null
  )->>'outcome' = 'forbidden',
  'buyer denied with valid session'
);

select pg_temp.expect_a2(
  public.admin_catalog_read_v2(
    '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102',
    'ADM-CATALOG-L', null, null, 25, null, null
  )->>'outcome' = 'forbidden',
  'metrics capability does not authorize catalog'
);

select pg_temp.expect_a2(
  public.admin_catalog_read_v2(
    '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102',
    'ADM-METRICS-P', null, null, 25, null, null
  )->'data' = '{"active_products":{"status":"ready","value":1},"low_stock":{"status":"unavailable","value":null},"low_stock_threshold":null}'::jsonb,
  'exact demo-only metrics and unset threshold'
);

reset role;
insert into ongkirin_admin.operator_capabilities (operator_id, operation)
values ('00000000-0000-4000-8000-000000000002', 'ADM-CATALOG-L');
insert into ongkirin_admin.catalog_settings (low_stock_threshold) values (2);

set local role service_role;
select pg_temp.expect_a2(
  public.admin_catalog_read_v2(
    '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102',
    'ADM-METRICS-P', null, null, 25, null, null
  ) #> '{data,low_stock}' = '{"status":"ready","value":1}'::jsonb,
  'low stock threshold is inclusive and uses stock minus reservations'
);

select pg_temp.expect_a2(
  public.admin_catalog_read_v2(
    '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102',
    'ADM-CATALOG-L', null, null, 51, null, null
  )->>'outcome' = 'invalid_request',
  'direct RPC enforces page limit'
);

with first_page as (
  select public.admin_catalog_read_v2(
    '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102',
    'ADM-CATALOG-L', null, null, 1, null, null
  )->'data' as data
), second_page as (
  select public.admin_catalog_read_v2(
    '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102',
    'ADM-CATALOG-L', null, null, 1, data #>> '{next_anchor,slug}', (data #>> '{next_anchor,id}')::uuid
  )->'data' as data
  from first_page
)
select pg_temp.expect_a2(
  f.data #>> '{items,0,slug}' = 'ad05-local'
  and f.data #> '{items,0}' @> '{"stock":4,"reserved_stock":2,"available_qty":2,"image_url":null}'::jsonb
  and s.data #>> '{items,0,slug}' = 'ad05-local-inactive'
  and s.data->'next_anchor' = 'null'::jsonb,
  'two stable pages omit non-demo rows and unapproved image URLs'
) from first_page f cross join second_page s;

select pg_temp.expect_a2(
  public.admin_catalog_read_v2(
    '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102',
    'ADM-CATALOG-L', '00000000-0000-4000-8000-000000000198', false, 25, null, null
  )->'data' = '{"items":[],"next_anchor":null}'::jsonb,
  'category and active filter return an exact empty page'
);

reset role;
update public.products set is_active = false where is_demo is true;
set local role service_role;
select pg_temp.expect_a2(
  public.admin_catalog_read_v2(
    '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102',
    'ADM-METRICS-P', null, null, 25, null, null
  )->'data' = '{"active_products":{"status":"ready","value":0},"low_stock":{"status":"ready","value":0},"low_stock_threshold":2}'::jsonb,
  'verified empty scope returns zero'
);

reset role;
delete from auth.sessions where id = '00000000-0000-4000-8000-000000000102';
set local role service_role;
select pg_temp.expect_a2(
  public.admin_catalog_read_v2(
    '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102',
    'ADM-CATALOG-L', null, null, 25, null, null
  )->>'outcome' = 'auth_required',
  'revoked operator session is denied before catalog lookup'
);
rollback;
\echo PASS A2 grants, auth, capability isolation, demo scope, thresholds and keyset pagination
