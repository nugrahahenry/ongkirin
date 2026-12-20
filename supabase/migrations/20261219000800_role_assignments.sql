-- Server-managed role assignment for the first application users.
-- Clients never receive write access to this table.

create table if not exists public.role_assignments (
  email text primary key check (email = lower(email)),
  role text not null check (role in ('user', 'admin')),
  created_at timestamptz not null default timezone('utc', now())
);

insert into public.role_assignments (email, role)
values
  ('henrynugraha1210@gmail.com', 'admin'),
  ('diegoadrian870@gmail.com', 'user')
on conflict (email) do update
set role = excluded.role;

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
  for each row execute procedure public.handle_new_user();

update public.profiles profile
   set role = assignment.role,
       updated_at = timezone('utc', now())
  from auth.users auth_user
  join public.role_assignments assignment
    on assignment.email = lower(auth_user.email)
 where profile.id = auth_user.id;
