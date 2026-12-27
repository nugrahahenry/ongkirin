-- AD-05 A1 metadata only. Safe to run before or after the A1 migration.
-- database_checks_pass covers database access boundaries, not Edge/Auth runtime.
with api_roles(name) as (
  values ('anon'), ('authenticated'), ('service_role')
), expected_auth_columns(relation, column_name, type_name) as (
  values ('auth.sessions', 'id', 'uuid'),
         ('auth.sessions', 'user_id', 'uuid'),
         ('auth.sessions', 'not_after', 'timestamptz'),
         ('auth.users', 'id', 'uuid'),
         ('auth.users', 'banned_until', 'timestamptz'),
         ('auth.users', 'email_confirmed_at', 'timestamptz')
), auth_metadata as (
  select e.*,
    exists (
      select 1 from pg_attribute a
      where a.attrelid = to_regclass(e.relation) and a.attname = e.column_name
        and a.atttypid = to_regtype(e.type_name) and not a.attisdropped
    ) as passed
  from expected_auth_columns e
), expected_functions(signature, expect_definer) as (
  values ('public.admin_read_v1(uuid,uuid,text)', false),
         ('ongkirin_admin.read_a1(uuid,uuid,text)', true)
), functions as (
  select e.signature, e.expect_definer, p.oid, p.prosecdef, p.provolatile,
    coalesce(p.proconfig && array['search_path=""', 'search_path='], false) as empty_search_path,
    encode(sha256(convert_to(replace(pg_get_functiondef(p.oid), E'\r\n', E'\n'), 'UTF8')), 'hex') as definition_sha256,
    exists (
      select 1 from aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
      where a.grantee = 0 and a.privilege_type = 'EXECUTE'
    ) as public_execute
  from expected_functions e left join pg_proc p on p.oid = to_regprocedure(e.signature)
), function_grants as (
  select f.signature, r.name as role,
    has_function_privilege(r.name, f.oid, 'EXECUTE') as can_execute,
    f.oid is not null
      and (has_function_privilege(r.name, f.oid, 'EXECUTE') is not distinct from (r.name = 'service_role')) as passed
  from functions f cross join api_roles r
), function_metadata as (
  select f.signature, f.oid is not null as present, f.prosecdef as security_definer,
    f.provolatile = 's' as stable, f.empty_search_path, f.definition_sha256, f.public_execute,
    (select jsonb_object_agg(g.role, g.can_execute) from function_grants g where g.signature = f.signature) as execute,
    f.oid is not null and f.prosecdef = f.expect_definer and f.provolatile = 's'
      and f.empty_search_path and not f.public_execute
      and (select bool_and(g.passed) from function_grants g where g.signature = f.signature) as passed
  from functions f
), private_schema as (
  select to_regnamespace('ongkirin_admin') as oid
), schema_metadata as (
  select r.name as role,
    has_schema_privilege(r.name, s.oid, 'USAGE') as can_use,
    has_schema_privilege(r.name, s.oid, 'CREATE') as can_create,
    s.oid is not null
      and (has_schema_privilege(r.name, s.oid, 'USAGE') is not distinct from (r.name = 'service_role'))
      and not has_schema_privilege(r.name, s.oid, 'CREATE') as passed
  from private_schema s cross join api_roles r
), expected_tables(name) as (
  values ('operator_capabilities'), ('approved_demo_stores')
), tables as (
  select e.name, c.oid, c.relrowsecurity,
    (select count(*) from pg_policies p
     where p.schemaname = 'ongkirin_admin' and p.tablename = e.name) as policy_count
  from expected_tables e left join pg_class c
    on c.oid = to_regclass(format('ongkirin_admin.%I', e.name))
), table_grants as (
  select t.name, r.name as role,
    has_any_column_privilege(r.name, t.oid, 'SELECT, INSERT, UPDATE, REFERENCES')
      or has_table_privilege(r.name, t.oid, 'DELETE, TRUNCATE, TRIGGER') as has_access
  from tables t cross join api_roles r
), table_metadata as (
  select t.name, t.oid is not null as present, t.relrowsecurity as rls, t.policy_count,
    (select jsonb_object_agg(g.role, g.has_access) from table_grants g where g.name = t.name) as direct_access,
    t.oid is not null and t.relrowsecurity and t.policy_count = 0
      and (select bool_and(not g.has_access) from table_grants g where g.name = t.name) as passed
  from tables t
)
select jsonb_build_object(
  'database_checks_pass',
    (select bool_and(passed) from auth_metadata)
    and (select bool_and(passed) from function_metadata)
    and (select bool_and(passed) from schema_metadata)
    and (select bool_and(passed) from table_metadata),
  'auth_columns', (select jsonb_agg(to_jsonb(a) order by relation, column_name) from auth_metadata a),
  'functions', (select jsonb_agg(to_jsonb(f) order by signature) from function_metadata f),
  'private_schema_grants', (select jsonb_agg(to_jsonb(s) order by role) from schema_metadata s),
  'private_tables', (select jsonb_agg(to_jsonb(t) order by name) from table_metadata t)
) as ad05_a1_database_preflight;
