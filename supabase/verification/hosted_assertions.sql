-- In-transaction checks. Fail closed on database API defaults and privilege drift.
revoke all on all tables in schema ongkirin_ops from public,anon,authenticated,service_role;
revoke all on all functions in schema ongkirin_ops from public,anon,authenticated;
revoke all on all functions in schema ongkirin_admin from public,anon,authenticated;
do $checks$
declare
  names text[]:=array['admin_read_v1','admin_catalog_read_v2','admin_stock_v1',
    'admin_catalog_write_v1','admin_orders_read_v1','admin_analytics_read_v1','admin_timing_v1',
    'ongkirin_dispatch_v1','ongkirin_support_v1','ongkirin_store_v1','ongkirin_inbox_v1',
    'ongkirin_seller_v1','ongkirin_report_v1','ongkirin_visit_v1'];
begin
  if exists(select from unnest(names) n where (select count(*) from pg_proc p
    where p.pronamespace='public'::regnamespace and p.proname=n)<>1)
  or exists(select from pg_proc p where p.pronamespace='public'::regnamespace and p.proname=any(names)
    and (p.prosecdef or not has_function_privilege('service_role',p.oid,'EXECUTE')
      or has_function_privilege('anon',p.oid,'EXECUTE')
      or has_function_privilege('authenticated',p.oid,'EXECUTE')))
  then raise exception 'Unexpected public RPC access'; end if;

  if exists(select from pg_class c cross join unnest(array['anon','authenticated','service_role']) r
    where c.relnamespace in ('ongkirin_ops'::regnamespace,'ongkirin_admin'::regnamespace)
    and c.relkind in ('r','p','v','m')
    and ((c.relkind in ('r','p') and not c.relrowsecurity)
      or exists(select from pg_policy where polrelid=c.oid)
      or has_table_privilege(r,c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,TRIGGER,REFERENCES')
      or has_any_column_privilege(r,c.oid,'SELECT,INSERT,UPDATE,REFERENCES')))
  or exists(select from unnest(array['anon','authenticated']) r where
    has_schema_privilege(r,'ongkirin_ops','USAGE,CREATE') or has_schema_privilege(r,'ongkirin_admin','USAGE,CREATE'))
  then raise exception 'Unexpected private table or schema access'; end if;

  if exists(select from ongkirin_ops.participants) or exists(select from ongkirin_ops.operator)
    or exists(select from ongkirin_ops.store_scope)
    or exists(select from ongkirin_admin.approved_demo_stores)
    or exists(select from ongkirin_admin.operator_capabilities)
    or exists(select from ongkirin_ops.wallet_entries) or exists(select from ongkirin_ops.evidence)
  then raise exception 'Deployment must not enroll accounts, stores or orders'; end if;
end $checks$;
