-- Read-only structural verification (no role impersonation or credentials).
-- Run on isolated DB after 014/015. All checks should be true.
-- Runtime RLS tests with two actual identities are still required.
select 'profile_name_update' as check_name, has_column_privilege('authenticated','public.profiles','full_name','UPDATE') as passed
union all select 'profile_phone_update',has_column_privilege('authenticated','public.profiles','phone','UPDATE')
union all select 'role_not_writable',not has_column_privilege('authenticated','public.profiles','role','UPDATE')
union all select 'id_not_writable',not has_column_privilege('authenticated','public.profiles','id','UPDATE')
union all select 'timestamp_not_writable',not has_column_privilege('authenticated','public.profiles','updated_at','UPDATE')
union all select 'anon_profile_not_readable',not has_any_column_privilege('anon','public.profiles','SELECT')
union all select 'anon_assignments_not_readable',not has_any_column_privilege('anon','public.role_assignments','SELECT')
union all select 'auth_assignments_not_readable',not has_any_column_privilege('authenticated','public.role_assignments','SELECT')
union all select 'auth_assignments_not_insertable',not has_any_column_privilege('authenticated','public.role_assignments','INSERT')
union all select 'auth_assignments_not_writable',not has_any_column_privilege('authenticated','public.role_assignments','UPDATE')
union all select 'auth_assignments_not_deletable',not has_table_privilege('authenticated','public.role_assignments','DELETE')
union all select 'products_anon_read',has_table_privilege('anon','public.products','SELECT')
union all select 'products_auth_no_insert',not has_any_column_privilege('authenticated','public.products','INSERT')
union all select 'products_auth_no_update',not has_any_column_privilege('authenticated','public.products','UPDATE')
union all select 'products_auth_no_delete',not has_table_privilege('authenticated','public.products','DELETE')
union all select 'payment_status_readable',has_column_privilege('authenticated','public.payments','status','SELECT')
union all select 'payment_payload_private',not has_column_privilege('authenticated','public.payments','raw_response','SELECT')
union all select 'payment_token_private',not has_column_privilege('authenticated','public.payments','snap_token','SELECT')
union all select 'payment_transaction_id_private',not has_column_privilege('authenticated','public.payments','transaction_id','SELECT')
union all select 'payment_auth_not_writable',not has_any_column_privilege('authenticated','public.payments','UPDATE')
union all select 'payment_anon_not_readable',not has_any_column_privilege('anon','public.payments','SELECT')
union all select 'finalize_auth_denied',not has_function_privilege('authenticated','public.finalize_paid_order(uuid)','EXECUTE')
union all select 'finalize_anon_denied',not has_function_privilege('anon','public.finalize_paid_order(uuid)','EXECUTE')
union all select 'finalize_server_allowed',has_function_privilege('service_role','public.finalize_paid_order(uuid)','EXECUTE')
union all select 'default_address_auth_allowed',has_function_privilege('authenticated','public.set_default_address(uuid)','EXECUTE')
union all select 'default_address_anon_denied',not has_function_privilege('anon','public.set_default_address(uuid)','EXECUTE')
union all select 'admin_helper_auth_allowed',has_function_privilege('authenticated','public.is_admin()','EXECUTE')
union all select 'admin_helper_anon_denied',not has_function_privilege('anon','public.is_admin()','EXECUTE');

-- Verify RLS is enabled; result should show all true. Compare policies against
-- the expected policy names and predicates; unexpected permissive policies fail review.
select c.relname, c.relrowsecurity from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relname in ('profiles','products','addresses','cart_items',
  'orders','order_items','shipping_quotes','payments','invoices','role_assignments',
  'favorites','stores','product_categories','product_images','bundle_items') order by c.relname;
select tablename, policyname, roles, cmd, qual, with_check from pg_policies
where schemaname='public' order by tablename, policyname;
