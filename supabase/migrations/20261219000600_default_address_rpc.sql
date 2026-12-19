-- Atomically switch a user's default shipping address.

create or replace function public.set_default_address(p_address_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  address_owner uuid;
begin
  select user_id
    into address_owner
    from public.addresses
   where id = p_address_id;

  if address_owner is null or auth.uid() is null or address_owner <> auth.uid() then
    raise exception 'Alamat tidak ditemukan';
  end if;

  update public.addresses
     set is_default = false,
         updated_at = timezone('utc', now())
   where user_id = address_owner
     and is_default = true;

  update public.addresses
     set is_default = true,
         updated_at = timezone('utc', now())
   where id = p_address_id;
end;
$$;

revoke all on function public.set_default_address(uuid) from public, anon;
grant execute on function public.set_default_address(uuid) to authenticated;
