-- Priority A read-only inventory for the linked Supabase project.
-- Run with psql using a password supplied interactively. Never commit output
-- or include credentials in logs.

select current_database() as database_name, current_user as database_user,
       now() as observed_at;

select table_schema, table_name
from information_schema.tables
where table_schema in ('public', 'auth', 'storage')
  and table_name in (
    'profiles','user_profiles','products','product_categories','addresses',
    'stores','cart_items','orders','order_items','shipping_quotes','payments',
    'invoices','buckets','objects','e3_checkout_quotes','e3_checkout_requests',
    'e3_inventory_reservations','e3_cart_claims','e3_payment_sessions',
    'e3_payment_events'
  )
order by table_schema, table_name;

select table_schema, table_name, column_name, data_type, is_nullable
from information_schema.columns
where table_schema in ('public', 'auth', 'storage')
  and table_name in (
    'profiles','user_profiles','products','product_categories','addresses',
    'stores','cart_items','orders','order_items','shipping_quotes','payments',
    'invoices','buckets','objects','e3_checkout_quotes','e3_checkout_requests',
    'e3_inventory_reservations','e3_cart_claims','e3_payment_sessions',
    'e3_payment_events'
  )
order by table_schema, table_name, ordinal_position;

select n.nspname as schema_name, c.relname as table_name,
       c.relrowsecurity as rls_enabled, c.relforcerowsecurity as rls_forced
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname in ('public', 'storage')
  and c.relname in (
    'profiles','user_profiles','products','product_categories','addresses',
    'stores','cart_items','orders','order_items','shipping_quotes','payments',
    'invoices','buckets','objects','e3_checkout_quotes','e3_checkout_requests',
    'e3_inventory_reservations','e3_cart_claims','e3_payment_sessions',
    'e3_payment_events'
  )
order by schema_name, table_name;

select schemaname, tablename, policyname, roles, cmd, qual, with_check
from pg_policies
where schemaname in ('public', 'storage')
order by schemaname, tablename, policyname;

select table_schema, table_name, grantee, privilege_type
from information_schema.table_privileges
where table_schema in ('public', 'storage')
  and grantee in ('anon', 'authenticated', 'service_role')
order by table_schema, table_name, grantee, privilege_type;

select count(*) as auth_user_count from auth.users;
select role, count(*) as profile_count
from public.profiles
group by role
order by role;

select count(*) as active_store_count from public.stores where is_active;
select id, code, name, district, city, province, rajaongkir_location_id,
       packing_weight_grams, is_demo, is_active
from public.stores
order by name, id;

select count(*) as active_product_count
from public.products
where is_active;

select routine_schema, routine_name, specific_name
from information_schema.routines
where routine_schema = 'public'
  and routine_name in (
    'commit_checkout_v2','claim_payment_session','complete_payment_session',
    'mark_payment_session_unknown','apply_verified_payment_v2',
    'increment_cart_item','set_cart_item_quantity'
  )
order by routine_name, specific_name;

select table_schema, table_name, column_name, grantee, privilege_type
from information_schema.column_privileges
where table_schema = 'public'
  and table_name = 'cart_items'
  and grantee in ('anon', 'authenticated', 'service_role')
order by table_name, column_name, grantee, privilege_type;

-- Migration history exists only when the Supabase CLI migration ledger is
-- installed. Missing rows are evidence to reconcile, never a reason to push.
select table_schema, table_name
from information_schema.tables
where table_schema = 'supabase_migrations'
  and table_name = 'schema_migrations';

select version, name
from supabase_migrations.schema_migrations
order by version;
