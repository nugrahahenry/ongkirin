-- Keep paid-order finalization idempotent and remove only the purchased items.
-- This replaces the original function without deleting any existing data.

create or replace function public.finalize_paid_order(p_order_id uuid)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  current_payment_status text;
  current_user_id uuid;
  line record;
begin
  select payment_status, user_id
    into current_payment_status, current_user_id
    from public.orders
   where id = p_order_id
   for update;

  if current_payment_status is null then
    raise exception 'Order tidak ditemukan';
  end if;

  -- Midtrans can retry the same notification. Do not decrement twice.
  if current_payment_status = 'paid' then
    return true;
  end if;

  for line in
    select product_id, quantity
      from public.order_items
     where order_id = p_order_id
       and product_id is not null
  loop
    update public.products
       set stock = stock - line.quantity,
           updated_at = timezone('utc', now())
     where id = line.product_id
       and is_active = true
       and stock >= line.quantity;

    if not found then
      raise exception 'Stok produk tidak mencukupi';
    end if;
  end loop;

  update public.orders
     set payment_status = 'paid',
         status = case when status = 'pending' then 'processing' else status end,
         updated_at = timezone('utc', now())
   where id = p_order_id;

  -- Remove only the products purchased by this order. Items added later remain.
  delete from public.cart_items cart
   where cart.user_id = current_user_id
     and exists (
       select 1
         from public.order_items line
        where line.order_id = p_order_id
          and line.product_id = cart.product_id
     );

  return true;
end;
$$;

revoke all on function public.finalize_paid_order(uuid) from public, anon, authenticated;
grant execute on function public.finalize_paid_order(uuid) to service_role;
