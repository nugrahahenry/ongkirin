-- E2 REVIEW CANDIDATE. Requires verified baseline 001–013.
-- IMPORTANT: This deliberately deprivileges legacy email-assigned admins.
-- Obtain explicit approval for the role re-bootstrap before any remote use.
-- Re-provision the approved, independently verified auth.users UUID using the
-- separate admin script. Never seed an administrator by email or metadata.

-- Role is authoritative in profiles; ordinary account creation is always user.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name, phone, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    new.raw_user_meta_data ->> 'phone',
    'user'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;
-- Existing auth.users trigger points at this replaced function. No trigger gap.
revoke all on function public.handle_new_user() from public, anon, authenticated;

-- No auto-promotion for existing or future users. All legacy admins must be
-- reviewed; only the trusted operator can restore the approved UUID(s).
update public.profiles set role = 'user' where role = 'admin';

-- Retain the legacy table for reconciliation/history, but retire it from auth.
alter table public.role_assignments enable row level security;
revoke all on table public.role_assignments from public, anon, authenticated;

-- Both SQL privileges and RLS are needed. Even an app admin cannot edit roles,
-- other profiles, or timestamps through the client Data API.
alter table public.profiles enable row level security;
revoke all on table public.profiles from public, anon, authenticated;
revoke all privileges (id, full_name, phone, role, created_at, updated_at)
  on table public.profiles from public, anon, authenticated;
grant select on table public.profiles to authenticated;
grant update (full_name, phone) on table public.profiles to authenticated;
grant all on table public.profiles to service_role;

drop policy if exists profiles_select_own on public.profiles;
drop policy if exists profiles_admin_read on public.profiles;
drop policy if exists profiles_update_own on public.profiles;
drop policy if exists profiles_admin_update on public.profiles;
create policy profiles_select_own on public.profiles for select to authenticated
  using (id = (select auth.uid()));
create policy profiles_update_own on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- Role check for future authenticated admin endpoints. Confirmation is an
-- additional condition, not proof of real-world ownership by itself; the
-- operator must independently verify the account before assigning admin.
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
set row_security = off
as $$
  select exists (
    select 1 from public.profiles p
    join auth.users u on u.id = p.id
    where p.id = (select auth.uid())
      and p.role = 'admin'
      and u.email_confirmed_at is not null
      and u.email is not null
  );
$$;
revoke all on function public.is_admin() from public, anon, authenticated;
grant execute on function public.is_admin() to authenticated;

-- Catalog writes stay server-only in E1/E2, including existing products.
-- Do not grant direct admin writes or inactive reads before admin endpoints exist.
alter table public.products enable row level security;
revoke all on table public.products from public, anon, authenticated;
grant select on table public.products to anon, authenticated;
grant all on table public.products to service_role;
drop policy if exists products_public_read on public.products;
drop policy if exists products_admin_insert on public.products;
drop policy if exists products_admin_update on public.products;
drop policy if exists products_admin_delete on public.products;
create policy products_public_read on public.products for select to anon, authenticated
  using (is_active = true);

-- Preserve RPC boundaries from 004–006; trigger execution does not require
-- ordinary users to invoke trigger functions directly.
revoke all on function public.finalize_paid_order(uuid) from public, anon, authenticated;
grant execute on function public.finalize_paid_order(uuid) to service_role;
revoke all on function public.set_default_address(uuid) from public, anon;
grant execute on function public.set_default_address(uuid) to authenticated;
revoke all on function public.set_updated_at() from public, anon, authenticated;
revoke all on function public.e1_validate_bundle_item() from public, anon, authenticated;
revoke all on function public.e1_guard_bundle_kind() from public, anon, authenticated;
