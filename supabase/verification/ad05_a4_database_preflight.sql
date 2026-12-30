-- Metadata only. Run with A1-A3 preflights before and after an approved demo rollout.
with expected_rpcs(signature, security_definer) as (
  values
    ('public.admin_orders_read_v1(uuid,uuid,text,uuid,text,integer,timestamptz,uuid)', false),
    ('ongkirin_admin.read_orders_v1(uuid,uuid,text,uuid,text,integer,timestamptz,uuid)', true)
), rpc_metadata as (
  select e.signature, p.oid is not null as present, p.provolatile = 's' as stable,
    p.prosecdef = e.security_definer as security_mode_correct,
    coalesce(p.proconfig && array['search_path=""', 'search_path='], false) as empty_search_path,
    encode(sha256(convert_to(replace(pg_get_functiondef(p.oid), E'\r\n', E'\n'), 'UTF8')), 'hex') as definition_sha256,
    has_function_privilege('anon', p.oid, 'EXECUTE') as anon_execute,
    has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute,
    has_function_privilege('service_role', p.oid, 'EXECUTE') as service_execute,
    exists (
      select 1 from aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
      where a.grantee = 0 and a.privilege_type = 'EXECUTE'
    ) as public_execute
  from expected_rpcs e left join pg_proc p on p.oid = to_regprocedure(e.signature)
), cohort as (
  select c.oid,
    coalesce(c.relrowsecurity, false) as rls,
    (select count(*) from pg_policies
      where schemaname = 'ongkirin_admin' and tablename = 'demo_order_cohort') as policy_count,
    not exists (
      select 1 from aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) a where a.grantee = 0
    ) as public_table_grants_absent,
    not exists (
      select 1 from pg_attribute att
      cross join lateral aclexplode(att.attacl) a
      where att.attrelid = c.oid and att.attnum > 0 and not att.attisdropped and a.grantee = 0
    ) as public_column_grants_absent
  from (select to_regclass('ongkirin_admin.demo_order_cohort') as oid) r
  left join pg_class c on c.oid = r.oid
), api_grants as (
  select v.role, not (
    has_table_privilege(v.role, s.oid, 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
    or has_any_column_privilege(v.role, s.oid, 'SELECT,INSERT,UPDATE,REFERENCES')
  ) as direct_grants_absent
  from (values ('anon'), ('authenticated'), ('service_role')) v(role)
  cross join cohort s
)
select jsonb_build_object(
  'database_checks_pass', coalesce((
    select bool_and(present and stable and security_mode_correct and empty_search_path
      and not anon_execute and not authenticated_execute and service_execute and not public_execute)
    from rpc_metadata
  ), false) and (
    select s.oid is not null and s.rls and s.policy_count = 0
      and s.public_table_grants_absent and s.public_column_grants_absent
      and (select bool_and(direct_grants_absent) from api_grants)
    from cohort s
  ),
  'routines', (select jsonb_agg(to_jsonb(r) order by signature) from rpc_metadata r),
  'cohort', (select to_jsonb(s) - 'oid' || jsonb_build_object('present', s.oid is not null) from cohort s),
  'cohort_api_grants', (select jsonb_object_agg(role, direct_grants_absent) from api_grants)
) as ad05_a4_preflight;
