-- Registration / login: profile data hardening.
--
-- Roles were already safe (E2: handle_new_user always creates role 'user';
-- clients may update only full_name and phone, only on their own row). What
-- was missing:
--   1. No server-side validation of full_name / phone. Any client could store
--      a 1 MB name, control characters, or "abc" as a phone number, both via
--      sign-up metadata and via PATCH /rest/v1/profiles.
--   2. A bad value in sign-up metadata must never break sign-up itself (a
--      failing trigger turns into "Database error saving new user").
--   3. Accounts created before the trigger existed have no profile row, so
--      the app shows "Profil user tidak ditemukan" after login.
--   4. Google sign-in puts the display name in metadata "name", not
--      "full_name".

-- Normalize every write (sign-up trigger, client PATCH, service role).
create or replace function public.profiles_normalize()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.full_name := regexp_replace(
    regexp_replace(coalesce(new.full_name, ''), '[[:cntrl:]]', '', 'g'),
    '\s+', ' ', 'g');
  new.full_name := trim(new.full_name);
  new.phone := nullif(regexp_replace(coalesce(new.phone, ''), '[\s().-]', '', 'g'), '');
  if tg_op = 'UPDATE' and new.full_name = '' then
    raise exception using errcode = '23514', message = 'PROFILE_NAME_REQUIRED';
  end if;
  return new;
end;
$$;
revoke all on function public.profiles_normalize() from public, anon, authenticated;

drop trigger if exists profiles_normalize on public.profiles;
create trigger profiles_normalize
  before insert or update of full_name, phone on public.profiles
  for each row execute function public.profiles_normalize();

-- NOT VALID: enforced for every new write, existing rows are left untouched
-- (runbook step 1 counts them read-only).
alter table public.profiles drop constraint if exists profiles_full_name_length;
alter table public.profiles add constraint profiles_full_name_length
  check (char_length(full_name) <= 100) not valid;
alter table public.profiles drop constraint if exists profiles_phone_format;
alter table public.profiles add constraint profiles_phone_format
  check (phone is null or phone ~ '^\+?[0-9]{8,15}$') not valid;

-- Sign-up: same role rule as E2, but metadata is sanitized so it can never
-- make the auth.users insert fail.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  display_name text;
  raw_phone text;
begin
  display_name := coalesce(
    nullif(trim(meta ->> 'full_name'), ''),
    nullif(trim(meta ->> 'name'), ''),
    '');
  display_name := left(trim(regexp_replace(
    regexp_replace(display_name, '[[:cntrl:]]', '', 'g'), '\s+', ' ', 'g')), 100);
  raw_phone := nullif(regexp_replace(coalesce(meta ->> 'phone', ''), '[\s().-]', '', 'g'), '');
  if raw_phone is not null and raw_phone !~ '^\+?[0-9]{8,15}$' then
    raw_phone := null;
  end if;

  insert into public.profiles (id, full_name, phone, role)
  values (new.id, display_name, raw_phone, 'user')
  on conflict (id) do nothing;
  return new;
end;
$$;
revoke all on function public.handle_new_user() from public, anon, authenticated;

-- Backfill accounts that predate the trigger. Always role 'user'.
insert into public.profiles (id, full_name, phone, role)
select u.id,
       left(coalesce(nullif(trim(u.raw_user_meta_data ->> 'full_name'), ''),
                     nullif(trim(u.raw_user_meta_data ->> 'name'), ''), ''), 100),
       null,
       'user'
from auth.users u
where not exists (select 1 from public.profiles p where p.id = u.id)
on conflict (id) do nothing;
