-- REVIEW CANDIDATE, NOT A REMOTE MIGRATION.
-- Requires 001–016. These user-scoped RPCs replace client read-modify-write
-- when the E3 transaction feature flag is explicitly enabled.

create or replace function public.increment_cart_item(
  p_product_id uuid,
  p_quantity integer
)
returns public.cart_items
language plpgsql
security invoker
set search_path = ''
as $$
declare
  current_user_id uuid := (select auth.uid());
  result public.cart_items;
begin
  if current_user_id is null then
    raise exception using errcode = '42501', message = 'Authentication required';
  end if;
  if p_product_id is null or p_quantity is null or p_quantity <= 0 then
    raise exception using errcode = '22023', message = 'Invalid cart quantity';
  end if;
  if p_quantity > 100000 then
    raise exception using errcode = '22003', message = 'Cart quantity exceeds limit';
  end if;

  insert into public.cart_items (user_id, product_id, quantity)
  values (current_user_id, p_product_id, p_quantity)
  on conflict (user_id, product_id) do nothing
  returning * into result;
  if found then
    return result;
  end if;

  select * into result
  from public.cart_items
  where user_id = current_user_id and product_id = p_product_id
  for update;
  if result.quantity::bigint + p_quantity::bigint > 100000 then
    raise exception using errcode = '22003', message = 'Cart quantity exceeds limit';
  end if;
  update public.cart_items
  set quantity = result.quantity + p_quantity
  where id = result.id
  returning * into result;
  return result;
end;
$$;

create or replace function public.set_cart_item_quantity(
  p_cart_item_id uuid,
  p_quantity integer
)
returns public.cart_items
language plpgsql
security invoker
set search_path = ''
as $$
declare
  current_user_id uuid := (select auth.uid());
  result public.cart_items;
begin
  if current_user_id is null then
    raise exception using errcode = '42501', message = 'Authentication required';
  end if;
  if p_cart_item_id is null or p_quantity is null or p_quantity < 0 then
    raise exception using errcode = '22023', message = 'Invalid cart quantity';
  end if;
  if p_quantity > 100000 then
    raise exception using errcode = '22003', message = 'Cart quantity exceeds limit';
  end if;

  if p_quantity = 0 then
    delete from public.cart_items
    where id = p_cart_item_id and user_id = current_user_id;
    return null;
  end if;

  update public.cart_items
  set quantity = p_quantity
  where id = p_cart_item_id and user_id = current_user_id
  returning * into result;
  return result;
end;
$$;

revoke all on function public.increment_cart_item(uuid, integer)
  from public, anon, service_role;
grant execute on function public.increment_cart_item(uuid, integer)
  to authenticated;
revoke all on function public.set_cart_item_quantity(uuid, integer)
  from public, anon, service_role;
grant execute on function public.set_cart_item_quantity(uuid, integer)
  to authenticated;
