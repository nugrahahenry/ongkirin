-- SELECT only. Run after installation, with a role that can audit private
-- metadata. The query does not call any application RPC or read user details.
with private_tables as (
  select c.oid, c.relrowsecurity
  from pg_class c
  where c.relnamespace in ('ongkirin_ops'::regnamespace,'ongkirin_admin'::regnamespace)
    and c.relkind in ('r','p')
), expected_triggers(parent, name, handler) as (
  values ('public.products','ad05_product_revision','ongkirin_admin.track_product_revision()'),
         ('public.bundle_items','ad05_bundle_dependency','ongkirin_admin.guard_bundle_dependency()'),
         ('public.e3_checkout_requests','ongkirin_capture_order','ongkirin_ops.capture_order()')
), pilot as (
  select p.oid, p.prosecdef, p.proname from pg_proc p
   where p.pronamespace='public'::regnamespace
     and p.proname in ('admin_read_v1','admin_catalog_read_v2','admin_stock_v1',
       'admin_catalog_write_v1','admin_orders_read_v1','admin_analytics_read_v1','admin_timing_v1',
       'ongkirin_dispatch_v1','ongkirin_support_v1','ongkirin_store_v1','ongkirin_inbox_v1',
       'ongkirin_seller_v1','ongkirin_report_v1','ongkirin_visit_v1')
)
select jsonb_build_object(
  'pilot_rpc_ok',(select count(*)=14 and count(distinct proname)=14 and bool_and(
    not prosecdef and has_function_privilege('service_role',oid,'EXECUTE')
    and not has_function_privilege('anon',oid,'EXECUTE')
    and not has_function_privilege('authenticated',oid,'EXECUTE')) from pilot),
  'private_table_count',(select count(*) from private_tables),
  'private_tables_locked',not exists(
    select from private_tables t cross join unnest(array['anon','authenticated','service_role']) r
     where not t.relrowsecurity or exists(select from pg_policy where polrelid=t.oid)
     or has_table_privilege(r,t.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,TRIGGER,REFERENCES')
     or has_any_column_privilege(r,t.oid,'SELECT,INSERT,UPDATE,REFERENCES')),
  'private_schemas_locked',not exists(select from unnest(array['anon','authenticated']) r where
    has_schema_privilege(r,'ongkirin_ops','USAGE,CREATE') or has_schema_privilege(r,'ongkirin_admin','USAGE,CREATE')),
  'triggers_ok',not exists(select from expected_triggers e where not exists(
    select from pg_trigger t where t.tgrelid=to_regclass(e.parent) and t.tgname=e.name
      and t.tgfoid=to_regprocedure(e.handler) and t.tgenabled='O' and not t.tgisinternal)),
  'client_can_set_cancellation',exists(select from unnest(array['anon','authenticated']) r
    where has_column_privilege(r,'public.orders','shop_cancelled_at','INSERT,UPDATE')),
  'enrollment_empty',case when exists(select from private_tables t where row_security_active(t.oid))
    then null else not (
      exists(select from ongkirin_ops.participants) or exists(select from ongkirin_ops.operator)
      or exists(select from ongkirin_ops.store_scope) or exists(select from ongkirin_admin.approved_demo_stores)
      or exists(select from ongkirin_admin.operator_capabilities) or exists(select from ongkirin_admin.demo_order_cohort)
      or exists(select from ongkirin_ops.wallet_entries) or exists(select from ongkirin_ops.evidence)
    ) end
) as hosted_inventory;
