-- PROPOSAL ONLY. Keep this file outside supabase/migrations.
-- Do not run against linked production without a separate approval.
-- Stage A installs the missing server-managed role schema and trigger only.
-- It deliberately leaves role_assignments empty.

begin;
set local lock_timeout = '5s';

do $$
begin
  if to_regclass('public.profiles') is null then
    raise exception 'Preflight failed: public.profiles is missing';
  end if;

  if to_regclass('auth.users') is null then
    raise exception 'Preflight failed: auth.users is missing';
  end if;

  if to_regprocedure('public.handle_new_user()') is null then
    raise exception 'Preflight failed: public.handle_new_user() is missing';
  end if;

  if not exists (
    select 1
      from pg_trigger trigger_row
      join pg_class table_row on table_row.oid = trigger_row.tgrelid
      join pg_namespace schema_row on schema_row.oid = table_row.relnamespace
     where schema_row.nspname = 'auth'
       and table_row.relname = 'users'
       and trigger_row.tgname = 'on_auth_user_created'
       and not trigger_row.tgisinternal
  ) then
    raise exception 'Preflight failed: on_auth_user_created trigger is missing';
  end if;

  if to_regclass('public.role_assignments') is not null then
    raise exception 'Preflight failed: public.role_assignments already exists';
  end if;
end;
$$;

create table public.role_assignments (
  email text primary key check (email = lower(email)),
  role text not null check (role in ('user', 'admin')),
  created_at timestamptz not null default timezone('utc', now())
);

alter table public.role_assignments enable row level security;
revoke all on public.role_assignments from public, anon, authenticated;
grant select on public.role_assignments to service_role;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  assigned_role text;
begin
  select role
    into assigned_role
    from public.role_assignments
   where email = lower(new.email);

  insert into public.profiles (id, full_name, phone, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    new.raw_user_meta_data ->> 'phone',
    coalesce(assigned_role, 'user')
  )
  on conflict (id) do update
    set role = coalesce(public.profiles.role, excluded.role);

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

commit;

-- Stage B is intentionally excluded. Loading approved mappings and reconciling
-- existing profiles changes authorization state and requires separate approval.
