-- Read-only. Run after E0 schema inventory, before E2. No private row values.
select count(*) as profiles_total,
       count(*) filter (where p.role = 'admin') as existing_admins,
       count(*) filter (where p.role = 'admin' and u.email_confirmed_at is null) as unconfirmed_admins,
       count(*) filter (where u.id is null) as orphan_profiles
from public.profiles p left join auth.users u on u.id = p.id;
select count(*) as auth_users_without_profile from auth.users u
where not exists (select 1 from public.profiles p where p.id = u.id);
-- Inspect all effective policies and both kinds of grants (including unexpected policies).
select schemaname, tablename, policyname, roles, cmd, qual, with_check
from pg_policies where schemaname = 'public' order by tablename, policyname;
select grantee, table_name, privilege_type from information_schema.table_privileges
where table_schema = 'public' and grantee in ('PUBLIC','anon','authenticated','service_role')
order by table_name, grantee, privilege_type;
select grantee, table_name, column_name, privilege_type from information_schema.column_privileges
where table_schema = 'public' and grantee in ('PUBLIC','anon','authenticated')
and table_name in ('profiles','payments','role_assignments','products')
order by table_name, grantee, column_name, privilege_type;
-- Review inherited grants/memberships and additional SECURITY DEFINER RPCs separately.
select n.nspname, p.proname, pg_get_function_identity_arguments(p.oid) as args,
       p.prosecdef, p.proconfig, p.proacl
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public' and p.prosecdef order by p.proname;
