-- Read-only metadata check. Check effective grants as well as PUBLIC and RLS.
with expected(signature,definer,volatility) as (values
  ('public.admin_analytics_read_v1(uuid,uuid,text,integer)',false,'s'),
  ('ongkirin_admin.read_analytics_v1(uuid,uuid,text,integer)',true,'s'),
  ('public.admin_timing_v1(integer,text)',false,'v'),
  ('ongkirin_admin.record_timing_v1(integer,text)',true,'v')
), rpc as (
  select signature, coalesce(p.prosecdef=definer and p.provolatile::text=volatility
    and p.proconfig && array['search_path=""','search_path=']
    and has_function_privilege('service_role',p.oid,'EXECUTE')
    and not has_function_privilege('authenticated',p.oid,'EXECUTE')
    and not has_function_privilege('anon',p.oid,'EXECUTE')
    and not exists(select from aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a
      where a.grantee=0),false) as ok
  from expected left join pg_proc p on p.oid=to_regprocedure(signature)
), tables as (
  select name, coalesce(c.relrowsecurity and not exists(select from pg_policy where polrelid=c.oid)
    and not exists(select from aclexplode(coalesce(c.relacl,acldefault('r',c.relowner))) a where a.grantee=0)
    and not exists(select from unnest(array['anon','authenticated','service_role']) role_name
      where has_table_privilege(role_name,c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
         or has_any_column_privilege(role_name,c.oid,'SELECT,INSERT,UPDATE,REFERENCES')),false) as ok
  from unnest(array['timings','marketing_windows','courier_windows']) name
  left join pg_class c on c.oid=to_regclass('ongkirin_admin.'||name)
)
select jsonb_build_object('database_checks_pass',(select bool_and(ok) from rpc) and (select bool_and(ok) from tables),
  'rpc',(select jsonb_object_agg(signature,ok) from rpc),
  'private_tables',(select jsonb_object_agg(name,ok) from tables));
