-- AD-05 A1. This migration installs read-only RPCs and empty owner-managed allowlists.
create schema ongkirin_admin;
revoke all on schema ongkirin_admin from public, anon, authenticated, service_role;
grant usage on schema ongkirin_admin to service_role;

create table ongkirin_admin.operator_capabilities (
  operator_id uuid not null references public.profiles(id) on delete cascade,
  operation text not null check (operation in ('ADM-CAP', 'ADM-STORES', 'ADM-PROFILE')),
  primary key (operator_id, operation)
);

create table ongkirin_admin.approved_demo_stores (
  store_id uuid primary key references public.stores(id) on delete cascade,
  approved_address_line text not null check (btrim(approved_address_line) <> '')
);

alter table ongkirin_admin.operator_capabilities enable row level security;
alter table ongkirin_admin.approved_demo_stores enable row level security;
revoke all on ongkirin_admin.operator_capabilities, ongkirin_admin.approved_demo_stores
  from public, anon, authenticated, service_role;

-- The Edge Function verifies the token against project Auth before supplying these UUIDs.
-- Keep authorization and projection in one stable snapshot. Only this private helper
-- needs elevated access to the Auth schema and the owner-managed allowlists.
create function ongkirin_admin.read_a1(p_user_id uuid, p_session_id uuid, p_operation text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  snapshot_at timestamptz := statement_timestamp();
  own_profile record;
  projection jsonb;
begin
  if not exists (
    select 1
    from auth.sessions s
    join auth.users u on u.id = s.user_id
    where s.id = p_session_id and s.user_id = p_user_id
      and (s.not_after is null or s.not_after > snapshot_at)
      and (u.banned_until is null or u.banned_until <= snapshot_at)
  ) then
    return jsonb_build_object('outcome', 'auth_required');
  end if;

  select p.id, p.full_name, p.role into own_profile
  from public.profiles p
  join auth.users u on u.id = p.id
  where p.id = p_user_id and p.role = 'admin' and u.email_confirmed_at is not null;
  if not found or not exists (
    select 1
    from ongkirin_admin.operator_capabilities c
    where c.operator_id = p_user_id and c.operation = p_operation
  ) then
    return jsonb_build_object('outcome', 'forbidden');
  end if;

  case p_operation
    when 'ADM-CAP' then
      select jsonb_build_object(
        'role', own_profile.role,
        'capabilities', jsonb_agg(c.operation order by c.operation collate "C")
      ) into projection
      from ongkirin_admin.operator_capabilities c
      where c.operator_id = p_user_id;
    when 'ADM-STORES' then
      select jsonb_build_object('items', coalesce(jsonb_agg(jsonb_build_object(
        'id', s.id, 'name', s.name, 'district', s.district, 'city', s.city,
        'province', s.province, 'address_line', s.address_line,
        'rajaongkir_location_id', s.rajaongkir_location_id,
        'packing_weight_grams', s.packing_weight_grams
      ) order by s.name collate "C", s.id), '[]'::jsonb))
      into projection
      from public.stores s
      join ongkirin_admin.approved_demo_stores a
        on a.store_id = s.id and a.approved_address_line = s.address_line
      where s.is_demo is true and s.is_active is true
        and btrim(s.name) <> '' and btrim(s.district) <> ''
        and btrim(s.city) <> '' and btrim(s.province) <> '' and btrim(s.address_line) <> ''
        and s.rajaongkir_location_id > 0 and s.packing_weight_grams >= 0
        and s.latitude between -90 and 90 and s.longitude between -180 and 180;
    when 'ADM-PROFILE' then
      projection := jsonb_build_object(
        'id', own_profile.id, 'full_name', own_profile.full_name, 'role', own_profile.role
      );
    else
      return jsonb_build_object('outcome', 'forbidden');
  end case;

  return jsonb_build_object(
    'outcome', 'ready',
    'as_of', to_char(snapshot_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'),
    'data', projection
  );
end;
$$;

revoke all on function ongkirin_admin.read_a1(uuid, uuid, text)
  from public, anon, authenticated, service_role;
grant execute on function ongkirin_admin.read_a1(uuid, uuid, text) to service_role;

-- The routed RPC keeps invoker rights. The private function owns the narrow read projection.
create function public.admin_read_v1(p_user_id uuid, p_session_id uuid, p_operation text)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select ongkirin_admin.read_a1(p_user_id, p_session_id, p_operation);
$$;

revoke all on function public.admin_read_v1(uuid, uuid, text)
  from public, anon, authenticated, service_role;
grant execute on function public.admin_read_v1(uuid, uuid, text) to service_role;
