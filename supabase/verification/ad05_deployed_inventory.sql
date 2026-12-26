-- AD-05 read-only evidence for the linked project. Reads metadata only.
-- Review the result in the project. Share only pass/fail and definition hashes.

with watched_tables(name) as (
  values ('profiles'), ('role_assignments'), ('products'), ('product_categories'),
         ('product_images'), ('bundle_items'), ('stores'), ('addresses'), ('cart_items'),
         ('favorites'), ('orders'), ('order_items'), ('shipping_quotes'), ('payments'),
         ('invoices'), ('e3_checkout_quotes'), ('e3_checkout_requests'),
         ('e3_inventory_reservations'), ('e3_cart_claims'), ('e3_payment_sessions'),
         ('e3_payment_events')
), watched_routines(signature) as (
  values ('public.is_admin()'), ('public.handle_new_user()'),
         ('public.set_default_address(uuid)'), ('public.finalize_paid_order(uuid)'),
         ('public.commit_checkout_v2(uuid,uuid,uuid)'),
         ('public.apply_verified_payment_v2(uuid,text,text,text,bigint,text,text,text,boolean)')
), relations as (
  select name, to_regclass(format('public.%I', name)) as oid
  from watched_tables
), routines as (
  select signature, to_regprocedure(signature) as oid
  from watched_routines
), api_roles(name) as (
  values ('anon'), ('authenticated'), ('service_role')
)
select jsonb_build_object(
  'captured_at', transaction_timestamp(),
  'relations', (
    select jsonb_agg(jsonb_build_object(
      'name', relations.name, 'present', c.oid is not null,
      'rls', c.relrowsecurity, 'force_rls', c.relforcerowsecurity
    ) order by relations.name)
    from relations left join pg_class c on c.oid = relations.oid
  ),
  'policies', (
    select coalesce(jsonb_agg(to_jsonb(p) order by p.tablename, p.policyname), '[]'::jsonb)
    from pg_policies p where p.schemaname = 'public'
      and p.tablename in (select name from watched_tables)
  ),
  'effective_grants', (
    select jsonb_agg(jsonb_build_object(
      'relation', relations.name, 'role', api_roles.name,
      'select', has_table_privilege(api_roles.name, relations.oid, 'SELECT'),
      'insert', has_table_privilege(api_roles.name, relations.oid, 'INSERT'),
      'update', has_table_privilege(api_roles.name, relations.oid, 'UPDATE'),
      'delete', has_table_privilege(api_roles.name, relations.oid, 'DELETE'),
      'column_grants', (
        select jsonb_agg(jsonb_build_object(
          'column', a.attname,
          'select', has_column_privilege(api_roles.name, relations.oid, a.attnum, 'SELECT'),
          'insert', has_column_privilege(api_roles.name, relations.oid, a.attnum, 'INSERT'),
          'update', has_column_privilege(api_roles.name, relations.oid, a.attnum, 'UPDATE')
        ) order by a.attnum)
        from pg_attribute a where a.attrelid = relations.oid and a.attnum > 0 and not a.attisdropped
      )
    ) order by relations.name, api_roles.name)
    from relations cross join api_roles
  ),
  'routines', (
    select jsonb_agg(jsonb_build_object(
      'signature', routines.signature, 'present', p.oid is not null,
      'security_definer', p.prosecdef,
      'definition_sha256', encode(sha256(convert_to(pg_get_functiondef(p.oid), 'UTF8')), 'hex'),
      'anon_execute', has_function_privilege('anon', p.oid, 'EXECUTE'),
      'authenticated_execute', has_function_privilege('authenticated', p.oid, 'EXECUTE'),
      'service_execute', has_function_privilege('service_role', p.oid, 'EXECUTE')
    ) order by routines.signature)
    from routines left join pg_proc p on p.oid = routines.oid
  ),
  'api_bypass_rls', (
    select jsonb_object_agg(rolname, rolbypassrls) from pg_roles
    where rolname in (select name from api_roles)
  ),
  'auth_session_metadata', jsonb_build_object(
    'sessions_present', to_regclass('auth.sessions') is not null,
    'users_has_banned_until', exists (select 1 from information_schema.columns
      where table_schema = 'auth' and table_name = 'users' and column_name = 'banned_until')
  )
) as ad05_deployed_inventory;
