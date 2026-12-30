-- Metadata only. Run alongside the A1 and A2 preflights.
with expected(signature, definer, service_execute) as (
  values
    ('public.admin_stock_v1(uuid,uuid,text,uuid,integer,text,text,uuid)', false, true),
    ('ongkirin_admin.stock_v1(uuid,uuid,text,uuid,integer,text,text,uuid)', true, true),
    ('ongkirin_admin.track_product_revision()', true, false),
    ('public.admin_catalog_write_v1(uuid,uuid,text,uuid,text,uuid,jsonb)', false, true),
    ('ongkirin_admin.catalog_write_v1(uuid,uuid,text,uuid,text,uuid,jsonb)', true, true),
    ('ongkirin_admin.guard_bundle_dependency()', true, false)
), routines as (
  select e.signature, p.oid is not null
    and p.provolatile = 'v' and p.prosecdef = e.definer
    and coalesce(p.proconfig && array['search_path=""','search_path='], false)
    and not has_function_privilege('anon', p.oid, 'EXECUTE')
    and not has_function_privilege('authenticated', p.oid, 'EXECUTE')
    and has_function_privilege('service_role', p.oid, 'EXECUTE') = e.service_execute
    and not exists (
      select 1 from aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
      where a.grantee = 0 and a.privilege_type = 'EXECUTE'
    ) as passed
  from expected e left join pg_proc p on p.oid = to_regprocedure(e.signature)
), private_tables as (
  select t.name, c.oid is not null and c.relrowsecurity
    and not exists (select 1 from pg_policy where polrelid = c.oid)
    and not exists (
      select 1 from (values ('anon'), ('authenticated'), ('service_role')) r(name)
      where has_table_privilege(r.name, c.oid, 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
        or has_any_column_privilege(r.name, c.oid, 'SELECT,INSERT,UPDATE,REFERENCES')
    ) as passed
  from (values ('stock_audit'), ('product_revisions'), ('catalog_audit')) t(name)
  left join pg_class c on c.oid = to_regclass('ongkirin_admin.' || t.name)
), boundaries as (
  select exists (
    select 1 from pg_trigger t
    where t.tgrelid = to_regclass('public.products')
      and tgname = 'ad05_product_revision' and tgenabled in ('O', 'A')
      and tgfoid = to_regprocedure('ongkirin_admin.track_product_revision()')
      and tgtype = 21 -- AFTER INSERT OR UPDATE FOR EACH ROW
  ) as revision_trigger,
  exists (
    select 1 from pg_trigger t
    where t.tgrelid = to_regclass('public.bundle_items')
      and tgname = 'ad05_bundle_dependency' and tgenabled in ('O', 'A')
      and tgfoid = to_regprocedure('ongkirin_admin.guard_bundle_dependency()')
      and tgtype = 23 -- BEFORE INSERT OR UPDATE FOR EACH ROW
  ) as bundle_guard,
  not exists (
    select 1 from (values ('anon'), ('authenticated')) r(name)
    where has_column_privilege(r.name, 'public.products', 'stock', 'UPDATE')
       or has_column_privilege(r.name, 'public.products', 'reserved_stock', 'UPDATE')
  ) as client_stock_writes_blocked
)
select jsonb_build_object(
  'database_checks_pass', (select bool_and(passed) from routines)
    and (select bool_and(passed) from private_tables)
    and revision_trigger and bundle_guard and client_stock_writes_blocked,
  'routines', (select jsonb_object_agg(signature, passed) from routines),
  'private_tables', (select jsonb_object_agg(name, passed) from private_tables),
  'boundaries', to_jsonb(boundaries)
) as ad05_a3_preflight from boundaries;
