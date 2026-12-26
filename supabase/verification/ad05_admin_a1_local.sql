-- Run only against ongkirin_ad05_disposable on loopback. Assumes the existing
-- ad05_local_fixture.sql was loaded and Auth has users/sessions test tables.
\set ON_ERROR_STOP on
begin;
do $$ begin
  if current_database() <> 'ongkirin_ad05_disposable'
    or inet_server_addr() is distinct from '127.0.0.1'::inet then
    raise exception 'A1 fixture requires the named disposable loopback database';
  end if;
end $$;

create function pg_temp.expect_a1(p_ok boolean, p_case text) returns void
language plpgsql as $$
begin
  if p_ok is distinct from true then raise exception 'A1 assertion failed: %', p_case; end if;
end;
$$;

-- IDs ending in 101/102/103 identify buyer, operator and unconfirmed sessions.
insert into auth.sessions(id, user_id, not_after) values
  ('00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000001', null),
  ('00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000000002', null),
  ('00000000-0000-4000-8000-000000000103', '00000000-0000-4000-8000-000000000003', null),
  ('00000000-0000-4000-8000-000000000104', '00000000-0000-4000-8000-000000000002', now() - interval '1 hour');
update public.profiles set full_name = 'Operator Fixture', phone = '0000000'
where id = '00000000-0000-4000-8000-000000000002';

select pg_temp.expect_a1(
  not has_function_privilege('anon', 'public.admin_read_v1(uuid,uuid,text)', 'execute') and
  not has_function_privilege('authenticated', 'public.admin_read_v1(uuid,uuid,text)', 'execute') and
  has_function_privilege('service_role', 'public.admin_read_v1(uuid,uuid,text)', 'execute') and
  not has_schema_privilege('authenticated', 'ongkirin_admin', 'usage') and
  not has_table_privilege('service_role', 'ongkirin_admin.operator_capabilities', 'insert') and
  not has_table_privilege('service_role', 'ongkirin_admin.approved_demo_stores', 'select'),
  'RPC and private schema grants'
);

set local role authenticated;
do $$ begin
  begin
    perform public.admin_read_v1(
      '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102', 'ADM-PROFILE'
    );
    raise exception 'Authenticated caller reached service-only entrypoint';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

set local role service_role;
select pg_temp.expect_a1(public.admin_read_v1(
  '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102', 'ADM-CAP'
)->>'outcome' = 'forbidden', 'admin without grant denied by default');
reset role;

insert into ongkirin_admin.operator_capabilities(operator_id, operation)
select '00000000-0000-4000-8000-000000000002', operation
from (values ('ADM-CAP'), ('ADM-PROFILE'), ('ADM-STORES')) x(operation);
insert into ongkirin_admin.operator_capabilities(operator_id, operation) values
  ('00000000-0000-4000-8000-000000000001', 'ADM-CAP'),
  ('00000000-0000-4000-8000-000000000003', 'ADM-CAP');

set local role service_role;
do $$
declare
  operator_id uuid := '00000000-0000-4000-8000-000000000002';
  operator_session uuid := '00000000-0000-4000-8000-000000000102';
  result jsonb;
begin
  result := public.admin_read_v1(operator_id, operator_session, 'ADM-CAP');
  perform pg_temp.expect_a1(result->'data' = '{
    "role": "admin", "capabilities": ["ADM-CAP", "ADM-PROFILE", "ADM-STORES"]
  }'::jsonb and (result->>'as_of') ~ 'Z$', 'effective capability DTO');
  result := public.admin_read_v1(operator_id, operator_session, 'ADM-PROFILE');
  perform pg_temp.expect_a1(result->'data' = jsonb_build_object(
    'id', operator_id, 'full_name', 'Operator Fixture', 'role', 'admin'
  ), 'own profile exact projection, no phone or email');
  perform pg_temp.expect_a1(public.admin_read_v1(operator_id, operator_session, 'ADM-STORES')->'data'
    = '{"items":[]}'::jsonb, 'empty approved store list remains ready');
  perform pg_temp.expect_a1(public.admin_read_v1(operator_id, operator_session, 'ADM-ORDER-L')->>'outcome'
    = 'forbidden', 'later-wave operation unavailable');
  perform pg_temp.expect_a1(public.admin_read_v1(
    '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', 'ADM-CAP'
  )->>'outcome' = 'forbidden', 'ordinary buyer denied even with a capability');
  perform pg_temp.expect_a1(public.admin_read_v1(
    '00000000-0000-4000-8000-000000000003', '00000000-0000-4000-8000-000000000103', 'ADM-CAP'
  )->>'outcome' = 'forbidden', 'unconfirmed admin denied');
  perform pg_temp.expect_a1(public.admin_read_v1(
    operator_id, '00000000-0000-4000-8000-000000000101', 'ADM-PROFILE'
  )->>'outcome' = 'auth_required', 'session belongs to another user');
  perform pg_temp.expect_a1(public.admin_read_v1(
    operator_id, '00000000-0000-4000-8000-000000000104', 'ADM-CAP'
  )->>'outcome' = 'auth_required', 'expired session denied');
end $$;
reset role;

-- Unapproved, non-demo, inactive and changed-address rows must stay out.
insert into public.stores(id, code, name, district, city, province, address_line,
  rajaongkir_location_id, latitude, longitude, packing_weight_grams, is_demo, is_active)
values
  ('00000000-0000-4000-8000-000000000201', 'A1-A', 'A1 first', 'Fixture', 'Fixture', 'Fixture', 'Fixture', 1, 0, 0, 10, true, true),
  ('00000000-0000-4000-8000-000000000202', 'A1-B', 'A1 first', 'Fixture', 'Fixture', 'Fixture', 'Fixture', 2, 0, 0, 10, true, true),
  ('00000000-0000-4000-8000-000000000203', 'A1-C', 'A1 non-demo', 'Fixture', 'Fixture', 'Fixture', 'Fixture', 3, 0, 0, 10, false, true),
  ('00000000-0000-4000-8000-000000000204', 'A1-D', 'A1 inactive', 'Fixture', 'Fixture', 'Fixture', 'Fixture', 4, 0, 0, 10, true, false),
  ('00000000-0000-4000-8000-000000000205', 'A1-E', 'A1 changed', 'Fixture', 'Fixture', 'Fixture', 'Changed', 5, 0, 0, 10, true, true);
insert into ongkirin_admin.approved_demo_stores(store_id, approved_address_line)
select id, 'Fixture' from public.stores where code in ('A1-A','A1-B','A1-C','A1-D','A1-E');

set local role service_role;
do $$
declare
  result jsonb := public.admin_read_v1(
    '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102', 'ADM-STORES'
  );
begin
  perform pg_temp.expect_a1(
    jsonb_array_length(result->'data'->'items') = 2
    and result->'data'->'items'->0 = '{
      "id": "00000000-0000-4000-8000-000000000201", "name": "A1 first", "district": "Fixture",
      "city": "Fixture", "province": "Fixture", "address_line": "Fixture",
      "rajaongkir_location_id": 1, "packing_weight_grams": 10
    }'::jsonb
    and result->'data'->'items'->1->>'id' = '00000000-0000-4000-8000-000000000202',
    'store scope, field allowlist and tie-break by id'
  );
end $$;
reset role;

delete from ongkirin_admin.operator_capabilities
where operator_id = '00000000-0000-4000-8000-000000000002' and operation = 'ADM-STORES';
set local role service_role;
select pg_temp.expect_a1(public.admin_read_v1(
  '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102', 'ADM-STORES'
)->>'outcome' = 'forbidden', 'revoked capability is denied on next read');
select pg_temp.expect_a1(public.admin_read_v1(
  '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102', 'ADM-CAP'
)->'data'->'capabilities' = '["ADM-CAP","ADM-PROFILE"]'::jsonb, 'discovery omits revoked capability');
reset role;

update public.profiles set role = 'user' where id = '00000000-0000-4000-8000-000000000002';
set local role service_role;
select pg_temp.expect_a1(public.admin_read_v1(
  '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102', 'ADM-CAP'
)->>'outcome' = 'forbidden', 'demotion immediately denies a valid session');
reset role;

update public.profiles set role = 'admin' where id = '00000000-0000-4000-8000-000000000002';
update auth.users set banned_until = now() + interval '1 hour' where id = '00000000-0000-4000-8000-000000000002';
set local role service_role;
select pg_temp.expect_a1(public.admin_read_v1(
  '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102', 'ADM-CAP'
)->>'outcome' = 'auth_required', 'banned account denied');
reset role;

update auth.users set banned_until = null where id = '00000000-0000-4000-8000-000000000002';
delete from auth.sessions where id = '00000000-0000-4000-8000-000000000102';
set local role service_role;
select pg_temp.expect_a1(public.admin_read_v1(
  '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000102', 'ADM-CAP'
)->>'outcome' = 'auth_required', 'revoked session denied even with granted capability');
rollback;
\echo PASS A1 grants, capabilities, store scope, own profile, demotion, bans and session revocation
