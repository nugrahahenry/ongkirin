-- E3 stabilization migration candidate. Do not apply remotely without approval.
-- Adds a user-row lock before the idempotency lookup.
-- REVIEW CANDIDATE, NOT A REMOTE MIGRATION.
-- Requires 001–017. This is the database commit half of checkout v2.
-- Quote creation and all external network calls stay outside this transaction.

create or replace function public.commit_checkout_v2(
  p_user_id uuid,
  p_quote_id uuid,
  p_idempotency_key uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_quote public.e3_checkout_quotes%rowtype;
  existing_request public.e3_checkout_requests%rowtype;
  existing_order public.orders%rowtype;
  live_address public.addresses%rowtype;
  live_store public.stores%rowtype;
  live_product public.products%rowtype;
  live_cart public.cart_items%rowtype;
  line jsonb;
  items jsonb;
  address_snapshot jsonb;
  store_snapshot jsonb;
  courier_snapshot jsonb;
  product_id uuid;
  cart_item_id uuid;
  checkout_generation uuid;
  item_quantity integer;
  item_unit_price bigint;
  item_subtotal bigint;
  product_weight bigint := 0;
  calculated_subtotal bigint := 0;
  packing_weight integer;
  product_weight_snapshot integer;
  origin_id integer;
  destination_id integer;
  line_count integer;
  is_cart_checkout boolean;
  invoice_number text;
  order_id uuid;
  cart_claimed boolean := false;
  owner_exists boolean;
begin
  if p_user_id is null or p_quote_id is null or p_idempotency_key is null then
    raise exception using errcode = '22023', message = 'E3_INVALID_CHECKOUT_KEY';
  end if;

  select true into owner_exists
  from public.profiles
  where id = p_user_id
  for update;
  if coalesce(owner_exists, false) = false then
    raise exception using errcode = 'P0001', message = 'E3_USER_NOT_FOUND';
  end if;

  select * into existing_request
  from public.e3_checkout_requests
  where user_id = p_user_id and idempotency_key = p_idempotency_key;
  if found then
    if existing_request.quote_id <> p_quote_id then
      raise exception using errcode = 'P0001', message = 'E3_IDEMPOTENCY_CONFLICT';
    end if;
    select * into existing_order from public.orders where id = existing_request.order_id;
    if not found then
      raise exception using errcode = 'P0001', message = 'E3_ORDER_MISSING';
    end if;
    return jsonb_build_object(
      'order_id', existing_order.id,
      'invoice_number', existing_order.invoice_number,
      'status', existing_order.status,
      'payment_status', existing_order.payment_status,
      'total', existing_order.total,
      'idempotent_replay', true
    );
  end if;

  select * into current_quote
  from public.e3_checkout_quotes
  where id = p_quote_id and user_id = p_user_id
  for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'E3_QUOTE_NOT_FOUND';
  end if;
  -- The quote lock serializes same-key races. Re-read the request after the
  -- lock so the losing transaction returns the original order instead of
  -- surfacing a raw unique-constraint error.
  select * into existing_request
  from public.e3_checkout_requests
  where user_id = p_user_id and idempotency_key = p_idempotency_key;
  if found then
    if existing_request.quote_id <> p_quote_id then
      raise exception using errcode = 'P0001', message = 'E3_IDEMPOTENCY_CONFLICT';
    end if;
    select * into existing_order from public.orders where id = existing_request.order_id;
    if not found then
      raise exception using errcode = 'P0001', message = 'E3_ORDER_MISSING';
    end if;
    return jsonb_build_object(
      'order_id', existing_order.id,
      'invoice_number', existing_order.invoice_number,
      'status', existing_order.status,
      'payment_status', existing_order.payment_status,
      'total', existing_order.total,
      'idempotent_replay', true
    );
  end if;
  if current_quote.expires_at <= now() then
    raise exception using errcode = 'P0001', message = 'E3_QUOTE_EXPIRED';
  end if;
  if exists (
    select 1 from public.e3_checkout_requests
    where quote_id = current_quote.id
  ) then
    raise exception using errcode = 'P0001', message = 'E3_QUOTE_USED';
  end if;

  items := current_quote.snapshot -> 'items';
  address_snapshot := current_quote.snapshot -> 'address';
  store_snapshot := current_quote.snapshot -> 'store';
  courier_snapshot := current_quote.snapshot -> 'courier';
  if coalesce(jsonb_typeof(items), '') <> 'array' or jsonb_array_length(items) = 0
     or coalesce(jsonb_typeof(address_snapshot), '') <> 'object'
     or coalesce(jsonb_typeof(store_snapshot), '') <> 'object'
     or coalesce(jsonb_typeof(courier_snapshot), '') <> 'object' then
    raise exception using errcode = 'P0001', message = 'E3_INVALID_QUOTE_SNAPSHOT';
  end if;
  line_count := jsonb_array_length(items);
  is_cart_checkout := current_quote.checkout_source = 'cart';
  if not is_cart_checkout and line_count <> 1 then
    raise exception using errcode = 'P0001', message = 'E3_BUY_NOW_LINE_COUNT';
  end if;
  if exists (
    select 1
    from (
      select value ->> 'product_id' as product_key, count(*) as line_total
      from jsonb_array_elements(items)
      group by value ->> 'product_id'
      having count(*) > 1
    ) duplicate_lines
  ) then
    raise exception using errcode = 'P0001', message = 'E3_DUPLICATE_PRODUCT';
  end if;

  select * into live_address
  from public.addresses
  where id = current_quote.address_id and user_id = p_user_id
  for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'E3_ADDRESS_NOT_FOUND';
  end if;
  if live_address.recipient_name is distinct from address_snapshot ->> 'recipient_name'
     or live_address.phone is distinct from address_snapshot ->> 'phone'
     or live_address.address_line is distinct from address_snapshot ->> 'address_line'
     or live_address.district is distinct from nullif(address_snapshot ->> 'district', '')
     or live_address.city is distinct from address_snapshot ->> 'city'
     or live_address.province is distinct from address_snapshot ->> 'province'
     or live_address.postal_code is distinct from nullif(address_snapshot ->> 'postal_code', '') then
    raise exception using errcode = 'P0001', message = 'E3_ADDRESS_CHANGED';
  end if;

  select * into live_store
  from public.stores
  where id = current_quote.store_id and is_active
  for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'E3_STORE_UNAVAILABLE';
  end if;
  if live_store.name is distinct from store_snapshot ->> 'name'
     or live_store.packing_weight_grams is distinct from
        nullif(store_snapshot ->> 'packing_weight_grams', '')::integer then
    raise exception using errcode = 'P0001', message = 'E3_STORE_CHANGED';
  end if;

  origin_id := nullif(current_quote.snapshot ->> 'origin_id', '')::integer;
  destination_id := nullif(current_quote.snapshot ->> 'destination_id', '')::integer;
  product_weight_snapshot := nullif(current_quote.snapshot ->> 'product_weight_grams', '')::integer;
  packing_weight := nullif(current_quote.snapshot ->> 'packing_weight_grams', '')::integer;
  if origin_id is null or origin_id <= 0 or destination_id is null or destination_id <= 0
     or product_weight_snapshot is null or product_weight_snapshot <= 0
     or packing_weight is null or packing_weight < 0
     or packing_weight <> live_store.packing_weight_grams then
    raise exception using errcode = 'P0001', message = 'E3_INVALID_WEIGHT_CONTEXT';
  end if;

  for line in
    select value
    from jsonb_array_elements(items)
    order by (value ->> 'product_id')::uuid
  loop
    product_id := (line ->> 'product_id')::uuid;
    item_quantity := nullif(line ->> 'quantity', '')::integer;
    if product_id is null or item_quantity is null or item_quantity <= 0
       or item_quantity > 100000 then
      raise exception using errcode = 'P0001', message = 'E3_INVALID_LINE_QUANTITY';
    end if;
    select * into live_product
    from public.products
    where id = product_id
    for update;
    if not found or not live_product.is_active or live_product.category_id is null
       or live_product.weight_grams is null or live_product.weight_grams <= 0 then
      raise exception using errcode = 'P0001', message = 'E3_PRODUCT_UNAVAILABLE';
    end if;
    if live_product.stock::bigint - live_product.reserved_stock::bigint < item_quantity then
      raise exception using errcode = 'P0001', message = 'E3_INSUFFICIENT_SELLABLE_STOCK';
    end if;
    item_unit_price := nullif(line ->> 'unit_price', '')::bigint;
    if item_unit_price is null or item_unit_price <> live_product.price
       or (line ->> 'product_name') is distinct from live_product.name
       or nullif(line ->> 'sku', '') is distinct from live_product.sku
       or nullif(line ->> 'unit_weight_grams', '')::integer is distinct from live_product.weight_grams then
      raise exception using errcode = 'P0001', message = 'E3_PRODUCT_SNAPSHOT_CHANGED';
    end if;
    item_subtotal := item_unit_price * item_quantity::bigint;
    if nullif(line ->> 'subtotal', '')::bigint is distinct from item_subtotal then
      raise exception using errcode = 'P0001', message = 'E3_LINE_TOTAL_CHANGED';
    end if;
    calculated_subtotal := calculated_subtotal + item_subtotal;
    product_weight := product_weight + live_product.weight_grams::bigint * item_quantity::bigint;
  end loop;
  if calculated_subtotal <> current_quote.subtotal
     or current_quote.total <> current_quote.subtotal + current_quote.shipping_cost
     or product_weight <> product_weight_snapshot then
    raise exception using errcode = 'P0001', message = 'E3_QUOTE_TOTAL_CHANGED';
  end if;

  if is_cart_checkout then
    if exists (
      select 1
      from public.e3_checkout_requests r
      join public.orders o on o.id = r.order_id
      where r.user_id = p_user_id and r.active_cart_claim
        and o.status not in ('cancelled')
        and o.payment_status not in ('failed', 'expired', 'refunded')
    ) then
      raise exception using errcode = 'P0001', message = 'E3_ACTIVE_CART_CHECKOUT';
    end if;
    for line in
      select value
      from jsonb_array_elements(items)
      order by (value ->> 'product_id')::uuid
    loop
      cart_item_id := nullif(line ->> 'cart_item_id', '')::uuid;
      checkout_generation := nullif(line ->> 'checkout_generation', '')::uuid;
      item_quantity := nullif(line ->> 'quantity', '')::integer;
      if cart_item_id is null or checkout_generation is null then
        raise exception using errcode = 'P0001', message = 'E3_CART_SNAPSHOT_MISSING';
      end if;
      select * into live_cart
      from public.cart_items
      where id = cart_item_id and user_id = p_user_id
      for update;
      if not found or live_cart.product_id <> (line ->> 'product_id')::uuid
         or live_cart.checkout_generation <> checkout_generation
         or live_cart.quantity < item_quantity then
        raise exception using errcode = 'P0001', message = 'E3_CART_CHANGED';
      end if;
    end loop;
    cart_claimed := true;
  end if;

  invoice_number := 'ONG-E3-' || to_char(clock_timestamp(), 'YYYYMMDDHH24MISSMS')
    || '-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8));
  insert into public.orders (
    invoice_number, user_id, status, payment_status, subtotal, shipping_cost, total,
    origin_id, destination_id, weight_grams, courier_code, courier_name,
    courier_service, courier_etd, recipient_name, recipient_phone, shipping_address,
    store_id, store_name_snapshot, product_weight_grams, packing_weight_grams,
    checkout_version, checkout_source
  ) values (
    invoice_number, p_user_id, 'pending', 'pending', current_quote.subtotal,
    current_quote.shipping_cost, current_quote.total, origin_id, destination_id,
    product_weight_snapshot + packing_weight,
    courier_snapshot ->> 'code', courier_snapshot ->> 'name',
    courier_snapshot ->> 'service', courier_snapshot ->> 'etd',
    live_address.recipient_name, live_address.phone,
    concat_ws(', ', live_address.address_line, live_address.district,
      live_address.city, live_address.province, live_address.postal_code),
    live_store.id, live_store.name, product_weight_snapshot, packing_weight, 2,
    current_quote.checkout_source
  ) returning id into order_id;

  for line in
    select value
    from jsonb_array_elements(items)
    order by (value ->> 'product_id')::uuid
  loop
    product_id := (line ->> 'product_id')::uuid;
    item_quantity := (line ->> 'quantity')::integer;
    item_unit_price := (line ->> 'unit_price')::bigint;
    item_subtotal := (line ->> 'subtotal')::bigint;
    select * into live_product from public.products where id = product_id for update;
    insert into public.order_items (
      order_id, product_id, product_name, unit_price, quantity, subtotal,
      sku_snapshot, unit_weight_grams, unit_label_snapshot
    ) values (
      order_id, product_id, live_product.name, item_unit_price, item_quantity,
      item_subtotal, live_product.sku, live_product.weight_grams,
      live_product.unit_label
    );
    update public.products
    set reserved_stock = reserved_stock + item_quantity
    where id = product_id
      and stock::bigint - reserved_stock::bigint >= item_quantity;
    if not found then
      raise exception using errcode = 'P0001', message = 'E3_RESERVATION_RACE';
    end if;
    insert into public.e3_inventory_reservations (
      order_id, product_id, quantity, review_after
    ) values (
      order_id, product_id, item_quantity, now() + interval '30 minutes'
    );
    if is_cart_checkout then
      insert into public.e3_cart_claims (
        order_id, product_id, cart_item_id, checkout_generation, quantity
      ) values (
        order_id, product_id, (line ->> 'cart_item_id')::uuid,
        (line ->> 'checkout_generation')::uuid, item_quantity
      );
    end if;
  end loop;

  insert into public.shipping_quotes (
    order_id, courier_code, courier_name, service, description, cost, etd, is_selected
  ) values (
    order_id, courier_snapshot ->> 'code', courier_snapshot ->> 'name',
    courier_snapshot ->> 'service', coalesce(courier_snapshot ->> 'description', ''),
    current_quote.shipping_cost, coalesce(courier_snapshot ->> 'etd', ''), true
  );
  insert into public.invoices (order_id, invoice_number, status)
  values (order_id, invoice_number, 'unpaid');
  insert into public.e3_checkout_requests (
    user_id, idempotency_key, request_hash, quote_id, order_id,
    checkout_source, active_cart_claim
  ) values (
    p_user_id, p_idempotency_key, current_quote.request_hash, current_quote.id,
    order_id, current_quote.checkout_source, cart_claimed
  );
  insert into public.e3_payment_sessions (order_id, merchant_order_id)
  values (order_id, invoice_number);

  return jsonb_build_object(
    'order_id', order_id,
    'invoice_number', invoice_number,
    'status', 'pending',
    'payment_status', 'pending',
    'subtotal', current_quote.subtotal,
    'shipping_cost', current_quote.shipping_cost,
    'total', current_quote.total,
    'weight_grams', product_weight_snapshot + packing_weight,
    'idempotent_replay', false
  );
end;
$$;

revoke all on function public.commit_checkout_v2(uuid, uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.commit_checkout_v2(uuid, uuid, uuid)
  to service_role;


