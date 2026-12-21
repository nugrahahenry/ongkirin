-- E3 payment expiry, payment-method capture, and the buyer invoice document.
--
-- 1. orders.payment_expires_at existed since E3 foundation but nothing set it,
--    so an abandoned checkout held reserved_stock forever. New v2 orders now
--    get a 24h payment window (matches the default Snap lifetime), and old
--    pending v2 orders are backfilled from created_at.
-- 2. expire_unpaid_order_v2 cancels one overdue unpaid order and releases its
--    reservation. Edge Functions call it only after Midtrans reports that the
--    merchant order has no transaction; the sweeper below calls it after a
--    grace period. A settlement that still arrives later is NOT lost:
--    apply_verified_payment_v2 flags it as E3_PAID_AFTER_TERMINAL_ORDER.
-- 3. payments.payment_type / payment_bank are filled once from the verified
--    paid notification so the invoice can show the payment method.
-- 4. get_my_invoice_v2 returns the whole invoice for the signed-in owner.

alter table public.payments
  add column if not exists payment_bank text;

create or replace function public.e3_default_payment_expiry()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.checkout_version = 2 and new.payment_expires_at is null then
    new.payment_expires_at := now() + interval '24 hours';
  end if;
  return new;
end;
$$;

drop trigger if exists orders_e3_default_payment_expiry on public.orders;
create trigger orders_e3_default_payment_expiry
  before insert on public.orders
  for each row execute function public.e3_default_payment_expiry();

update public.orders
set payment_expires_at = created_at + interval '24 hours'
where checkout_version = 2
  and payment_expires_at is null
  and status = 'pending'
  and payment_status = 'pending';

create or replace function public.expire_unpaid_order_v2(
  p_order_id uuid,
  p_reason text default 'local_expire'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_order public.orders%rowtype;
  line record;
  reason text := left(coalesce(nullif(trim(p_reason), ''), 'local_expire'), 64);
begin
  if p_order_id is null then
    raise exception using errcode = '22023', message = 'E3_INVALID_ORDER';
  end if;

  select * into current_order
  from public.orders
  where id = p_order_id
  for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'E3_ORDER_NOT_FOUND';
  end if;
  if current_order.checkout_version <> 2
     or current_order.status <> 'pending'
     or current_order.payment_status <> 'pending' then
    return jsonb_build_object('result', 'not_payable', 'order_id', p_order_id,
      'status', current_order.status, 'payment_status', current_order.payment_status);
  end if;
  if current_order.payment_expires_at is null or current_order.payment_expires_at > now() then
    return jsonb_build_object('result', 'not_expired', 'order_id', p_order_id,
      'payment_expires_at', current_order.payment_expires_at);
  end if;

  if exists (
    select 1 from public.e3_inventory_reservations r
    join public.products p on p.id = r.product_id
    where r.order_id = p_order_id and r.status = 'held'
      and p.reserved_stock < r.quantity
  ) then
    update public.orders
    set fulfillment_review = true, updated_at = now()
    where id = p_order_id;
    return jsonb_build_object('result', 'review_required',
      'reason', 'E3_RESERVATION_RELEASE_MISMATCH', 'order_id', p_order_id);
  end if;

  for line in
    select r.product_id, r.quantity
    from public.e3_inventory_reservations r
    where r.order_id = p_order_id and r.status = 'held'
    order by r.product_id
  loop
    update public.products
    set reserved_stock = reserved_stock - line.quantity, updated_at = now()
    where id = line.product_id;
    update public.e3_inventory_reservations
    set status = 'released', resolved_at = now()
    where order_id = p_order_id and product_id = line.product_id
      and status = 'held';
  end loop;
  update public.e3_cart_claims
  set resolution = 'released'
  where order_id = p_order_id and resolution = 'pending';
  update public.e3_checkout_requests
  set active_cart_claim = false
  where order_id = p_order_id;

  insert into public.payments (order_id, provider, status)
  values (p_order_id, 'midtrans', 'expired')
  on conflict (order_id, provider) do update set
    status = case when public.payments.status = 'paid'
      then public.payments.status else 'expired' end,
    updated_at = now();
  update public.invoices
  set status = 'cancelled'
  where order_id = p_order_id;
  update public.orders
  set payment_status = 'expired',
      status = 'cancelled',
      fulfillment_review = false,
      updated_at = now()
  where id = p_order_id;
  update public.e3_payment_sessions
  set state = 'terminal',
      provider_status = reason,
      lease_until = null, next_check_at = null, updated_at = now()
  where order_id = p_order_id;

  return jsonb_build_object('result', 'expired', 'order_id', p_order_id,
    'payment_status', 'expired', 'reason', reason);
end;
$$;

revoke all on function public.expire_unpaid_order_v2(uuid, text)
  from public, anon, authenticated;
grant execute on function public.expire_unpaid_order_v2(uuid, text)
  to service_role;

-- Sweeper for orders nobody refreshes. Snap is created with a custom expiry
-- equal to payment_expires_at, so Midtrans refuses payment after that point;
-- the grace period absorbs late notifications for payments made just before.
create or replace function public.expire_stale_orders_v2(
  p_grace interval default interval '1 hour',
  p_limit integer default 100
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  candidate record;
  outcome jsonb;
  expired_count integer := 0;
  review_count integer := 0;
begin
  if p_grace is null or p_grace < interval '0' then
    raise exception using errcode = '22023', message = 'E3_INVALID_GRACE';
  end if;
  for candidate in
    select o.id
    from public.orders o
    where o.checkout_version = 2
      and o.status = 'pending'
      and o.payment_status = 'pending'
      and o.payment_expires_at is not null
      and o.payment_expires_at < now() - p_grace
    order by o.payment_expires_at
    limit greatest(1, least(coalesce(p_limit, 100), 500))
  loop
    outcome := public.expire_unpaid_order_v2(candidate.id, 'sweeper_expire');
    if outcome ->> 'result' = 'expired' then
      expired_count := expired_count + 1;
    elsif outcome ->> 'result' = 'review_required' then
      review_count := review_count + 1;
    end if;
  end loop;
  return jsonb_build_object('expired', expired_count, 'review_required', review_count);
end;
$$;

revoke all on function public.expire_stale_orders_v2(interval, integer)
  from public, anon, authenticated;
grant execute on function public.expire_stale_orders_v2(interval, integer)
  to service_role;

-- Payment method is display data for the invoice. First verified paid event
-- wins; later notifications never overwrite it.
create or replace function public.record_payment_method_v2(
  p_order_id uuid,
  p_payment_type text,
  p_bank text default null
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  normalized_type text := lower(trim(coalesce(p_payment_type, '')));
  normalized_bank text := nullif(lower(trim(coalesce(p_bank, ''))), '');
begin
  if p_order_id is null or normalized_type !~ '^[a-z0-9_]{1,32}$' then
    return false;
  end if;
  if normalized_bank is not null and normalized_bank !~ '^[a-z0-9_ ]{1,32}$' then
    normalized_bank := null;
  end if;
  update public.payments
  set payment_type = normalized_type,
      payment_bank = normalized_bank,
      updated_at = now()
  where order_id = p_order_id
    and provider = 'midtrans'
    and status = 'paid'
    and payment_type is null;
  return found;
end;
$$;

revoke all on function public.record_payment_method_v2(uuid, text, text)
  from public, anon, authenticated;
grant execute on function public.record_payment_method_v2(uuid, text, text)
  to service_role;

-- Invoice document for the signed-in buyer. Only the order owner gets data;
-- anyone else gets INVOICE_NOT_FOUND (no existence oracle).
create or replace function public.get_my_invoice_v2(p_order_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  caller uuid := auth.uid();
  o public.orders%rowtype;
  inv public.invoices%rowtype;
  pay public.payments%rowtype;
  items jsonb;
begin
  if caller is null then
    raise exception using errcode = '42501', message = 'AUTH_REQUIRED';
  end if;
  select * into o from public.orders where id = p_order_id and user_id = caller;
  if not found then
    raise exception using errcode = 'P0001', message = 'INVOICE_NOT_FOUND';
  end if;
  select * into inv from public.invoices where order_id = o.id;
  if not found then
    raise exception using errcode = 'P0001', message = 'INVOICE_NOT_FOUND';
  end if;
  select * into pay from public.payments
  where order_id = o.id and provider = 'midtrans'
  order by updated_at desc limit 1;

  select coalesce(jsonb_agg(jsonb_build_object(
      'product_name', i.product_name,
      'sku', i.sku_snapshot,
      'unit_label', i.unit_label_snapshot,
      'unit_price', i.unit_price,
      'quantity', i.quantity,
      'unit_weight_grams', i.unit_weight_grams,
      'subtotal', i.subtotal
    ) order by i.product_name, i.id), '[]'::jsonb)
  into items
  from public.order_items i
  where i.order_id = o.id;

  return jsonb_build_object(
    'invoice_number', inv.invoice_number,
    'invoice_status', inv.status,
    'issued_at', inv.issued_at,
    'paid_at', pay.paid_at,
    'order', jsonb_build_object(
      'id', o.id,
      'status', o.status,
      'payment_status', o.payment_status,
      'created_at', o.created_at,
      'payment_expires_at', o.payment_expires_at
    ),
    'seller', jsonb_build_object('store_name', o.store_name_snapshot),
    'buyer', jsonb_build_object(
      'name', o.recipient_name,
      'phone', o.recipient_phone,
      'address', o.shipping_address
    ),
    'shipping', jsonb_build_object(
      'courier_code', o.courier_code,
      'courier_name', o.courier_name,
      'service', o.courier_service,
      'etd', o.courier_etd,
      'weight_grams', o.weight_grams,
      'product_weight_grams', o.product_weight_grams,
      'packing_weight_grams', o.packing_weight_grams
    ),
    'items', items,
    'amounts', jsonb_build_object(
      'currency', 'IDR',
      'subtotal', o.subtotal,
      'shipping_cost', o.shipping_cost,
      'total', o.total
    ),
    'payment', case when pay.id is null then null else jsonb_build_object(
      'provider', pay.provider,
      'method', pay.payment_type,
      'bank', pay.payment_bank,
      'status', pay.status,
      'paid_at', pay.paid_at,
      'transaction_id', pay.transaction_id
    ) end
  );
end;
$$;

revoke all on function public.get_my_invoice_v2(uuid) from public, anon;
grant execute on function public.get_my_invoice_v2(uuid) to authenticated, service_role;
