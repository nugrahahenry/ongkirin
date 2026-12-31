-- Metadata only, no application rows, credentials or function sources.
with expected(name) as (
  values ('commit_checkout_v2'), ('apply_verified_payment_v2'),
    ('claim_payment_session'), ('complete_payment_session'), ('mark_payment_session_unknown'),
    ('admin_read_v1'), ('admin_catalog_read_v2'), ('admin_stock_v1'),
    ('admin_catalog_write_v1'), ('admin_orders_read_v1'), ('admin_analytics_read_v1'),
    ('admin_timing_v1'), ('ongkirin_store_v1'), ('ongkirin_support_v1'), ('ongkirin_dispatch_v1'),
    ('ongkirin_inbox_v1'), ('ongkirin_report_v1'), ('ongkirin_visit_v1'), ('ongkirin_seller_v1')
), funcs as (
  select p.proname, count(*) as variants,
    bool_and(not has_function_privilege('anon',p.oid,'execute')
      and not has_function_privilege('authenticated',p.oid,'execute')
      and has_function_privilege('service_role',p.oid,'execute')
      and not exists(select from aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a
        where a.grantee=0 and a.privilege_type='EXECUTE')) as api_grants_ok,
    min(encode(sha256(convert_to(replace(pg_get_functiondef(p.oid),E'\r\n',E'\n'),'UTF8')),'hex')) as sha
    from pg_proc p join expected on p.proname=expected.name
    where p.pronamespace='public'::regnamespace and p.prokind='f' group by p.proname
), required(name) as (
  values ('orders'),('profiles'),('addresses'),('order_items'),('cart_items'),('payments'),
    ('products'),('stores'),('invoices'),('e3_checkout_requests'),('e3_payment_events'),
    ('e3_checkout_quotes'),('e3_payment_sessions'),('e3_inventory_reservations'),('e3_cart_claims')
)
select jsonb_build_object(
  'history_present',to_regclass('supabase_migrations.schema_migrations') is not null,
  'admin_schema',to_regnamespace('ongkirin_admin') is not null,
  'operations_schema',to_regnamespace('ongkirin_ops') is not null,
  'review_schema',to_regnamespace('review_local') is not null,
  'auth_lock_privileges',has_table_privilege('postgres','auth.sessions','SELECT')
    and has_table_privilege('postgres','auth.users','SELECT')
    and has_any_column_privilege('postgres','auth.sessions','UPDATE')
    and has_any_column_privilege('postgres','auth.users','UPDATE'),
  'tables_missing_or_no_rls',coalesce((select jsonb_agg(name order by name) from required r
    where not exists(select from pg_class c where c.oid=to_regclass('public.'||r.name) and c.relrowsecurity)),'[]'),
  'unsafe_order_writes',exists(select from unnest(array['anon','authenticated']) r
    where has_any_column_privilege(r,to_regclass('public.orders'),'UPDATE,INSERT')
      or has_table_privilege(r,to_regclass('public.orders'),'DELETE,TRUNCATE')),
  'missing_rpc', (select jsonb_agg(name order by name) from expected e where not exists(select from funcs f where f.proname=e.name)),
  'unexpected_grants_or_overloads',coalesce((select jsonb_agg(proname order by proname) from funcs where not api_grants_ok or variants<>1),'[]'),
  'rpc_sha256',(select jsonb_object_agg(proname,sha) from funcs)
) as hosted_inventory;
