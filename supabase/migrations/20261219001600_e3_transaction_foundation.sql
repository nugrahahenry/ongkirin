-- REVIEW CANDIDATE, NOT A COMPLETE CHECKOUT IMPLEMENTATION.
-- Baseline 001–015 required. Deploy only in a disposable DB first.
-- Stop legacy commerce writes/payment creation before any remote cutover.
-- The RPCs/Edge Functions described in E3-TRANSACTION-SPEC must be implemented
-- and tested before enabling v2. Never invoke legacy finalize for v2 orders.

alter table public.products add column reserved_stock integer not null default 0;
alter table public.products add constraint products_e3_reservation_bounds
  check (reserved_stock >= 0 and reserved_stock <= stock);
-- stock = on hand; available = stock - reserved_stock. Update Flutter and catalog
-- read contract before enabling any reservations.

alter table public.orders
  add column checkout_version smallint not null default 1 check (checkout_version in (1,2)),
  add column checkout_source text check (checkout_source in ('cart','buy_now')),
  add column fulfillment_review boolean not null default false,
  add column payment_expires_at timestamptz,
  add constraint orders_e3_v2_context check (checkout_version = 1 or (
    checkout_source is not null and store_id is not null and store_name_snapshot is not null
    and origin_id is not null and origin_id > 0 and destination_id is not null and destination_id > 0
    and product_weight_grams is not null and packing_weight_grams is not null
    and weight_grams::bigint = product_weight_grams::bigint + packing_weight_grams::bigint
    and total = subtotal + shipping_cost));

-- Server-generated identity for cart contents. Increases preserve generation;
-- a decrease invalidates the snapshot, so payment will not consume edited lines.
alter table public.cart_items add column checkout_generation uuid not null default gen_random_uuid();
create function public.e3_cart_generation_guard() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    new.checkout_generation := gen_random_uuid();
  else
    if new.id <> old.id or new.user_id <> old.user_id or new.product_id <> old.product_id then
      raise exception 'Cart identity cannot be changed';
    end if;
    if new.quantity < old.quantity then new.checkout_generation := gen_random_uuid();
    else new.checkout_generation := old.checkout_generation; end if;
  end if;
  return new;
end;
$$;
create trigger e3_cart_generation_guard before insert or update on public.cart_items
for each row execute function public.e3_cart_generation_guard();
revoke all on function public.e3_cart_generation_guard() from public,anon,authenticated;
-- Existing REST insert/update/delete contract preserved; client cannot forge id/generation.
revoke insert,update on public.cart_items from public,anon,authenticated;
revoke all privileges (id,user_id,product_id,quantity,created_at,updated_at,checkout_generation)
  on public.cart_items from public,anon,authenticated;
grant select,delete on public.cart_items to authenticated;
grant insert(user_id,product_id,quantity),update(quantity) on public.cart_items to authenticated;

-- Private server quotes: JSON snapshots carry no credentials; no client direct access.
create table public.e3_checkout_quotes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete restrict,
  address_id uuid not null, -- immutable reference; revalidate live owned address at commit
  store_id uuid not null references public.stores(id) on delete restrict,
  checkout_source text not null check (checkout_source in ('cart','buy_now')),
  request_hash text not null check (request_hash ~ '^[0-9a-f]{64}$'),
  snapshot jsonb not null check (jsonb_typeof(snapshot) = 'object'),
  subtotal bigint not null check (subtotal >= 0),
  shipping_cost bigint not null check (shipping_cost > 0),
  total bigint not null check (total = subtotal + shipping_cost),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null check (expires_at > created_at)
);
-- Quotes retain an opaque address ID; the commit RPC must reject deleted/changed addresses.
create index e3_quote_expiry_idx on public.e3_checkout_quotes(expires_at);

create table public.e3_checkout_requests (
  user_id uuid not null references public.profiles(id) on delete restrict,
  idempotency_key uuid not null,
  request_hash text not null check (request_hash ~ '^[0-9a-f]{64}$'),
  quote_id uuid not null unique references public.e3_checkout_quotes(id) on delete restrict,
  order_id uuid not null unique references public.orders(id) on delete restrict,
  checkout_source text not null check (checkout_source in ('cart','buy_now')),
  active_cart_claim boolean not null default false,
  created_at timestamptz not null default now(),
  primary key(user_id,idempotency_key),
  check (not active_cart_claim or checkout_source = 'cart')
);
create unique index e3_one_active_cart_order on public.e3_checkout_requests(user_id) where active_cart_claim;

create table public.e3_inventory_reservations (
  order_id uuid not null references public.orders(id) on delete restrict,
  product_id uuid not null references public.products(id) on delete restrict,
  quantity integer not null check (quantity > 0),
  status text not null default 'held' check (status in ('held','consumed','released')),
  held_at timestamptz not null default now(),
  review_after timestamptz not null,
  resolved_at timestamptz,
  primary key(order_id,product_id),
  check (review_after > held_at),
  check ((status = 'held' and resolved_at is null) or (status <> 'held' and resolved_at is not null))
);
create index e3_reservation_due_idx on public.e3_inventory_reservations(review_after) where status = 'held';
create index e3_reservation_product_idx on public.e3_inventory_reservations(product_id) where status = 'held';

-- No FK to live cart row: deleted/recreated rows must remain distinguishable.
create table public.e3_cart_claims (
  order_id uuid not null references public.orders(id) on delete restrict,
  product_id uuid not null references public.products(id) on delete restrict,
  cart_item_id uuid not null,
  checkout_generation uuid not null,
  quantity integer not null check (quantity > 0),
  resolution text not null default 'pending' check (resolution in ('pending','consumed','preserved','released')),
  primary key(order_id,product_id)
);

-- One stable merchant order reference per v2 order. No automatic second attempt
-- when provider creation is ambiguous. Lease/fence is required in implementation.
create table public.e3_payment_sessions (
  order_id uuid primary key references public.orders(id) on delete restrict,
  merchant_order_id text not null unique,
  state text not null default 'not_started' check (state in ('not_started','creating','ready','unknown','terminal')),
  generation bigint not null default 0 check (generation >= 0),
  lease_until timestamptz,
  snap_token text,
  redirect_url text,
  provider_transaction_id text,
  next_check_at timestamptz,
  provider_status text,
  provider_expires_at timestamptz,
  updated_at timestamptz not null default now(),
  check (state <> 'ready' or (snap_token is not null and redirect_url is not null))
);
create index e3_payment_check_idx on public.e3_payment_sessions(next_check_at) where next_check_at is not null;

-- Verified notifications persist minimal data only. No raw customer/bank payload.
create table public.e3_payment_events (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete restrict,
  event_hash text not null unique check (event_hash ~ '^[0-9a-f]{64}$'),
  provider_transaction_id text,
  observed_status text not null,
  gross_amount bigint not null check (gross_amount > 0),
  received_at timestamptz not null default now(),
  processed_at timestamptz,
  result text check (result in ('applied','duplicate','ignored','review_required')),
  check ((processed_at is null) = (result is null))
);

alter table public.e3_checkout_quotes enable row level security;
alter table public.e3_checkout_requests enable row level security;
alter table public.e3_inventory_reservations enable row level security;
alter table public.e3_cart_claims enable row level security;
alter table public.e3_payment_sessions enable row level security;
alter table public.e3_payment_events enable row level security;
revoke all on public.e3_checkout_quotes,public.e3_checkout_requests,public.e3_inventory_reservations,
 public.e3_cart_claims,public.e3_payment_sessions,public.e3_payment_events from public,anon,authenticated;
grant all on public.e3_checkout_quotes,public.e3_checkout_requests,public.e3_inventory_reservations,
 public.e3_cart_claims,public.e3_payment_sessions,public.e3_payment_events to service_role;
-- No client policies on these tables. Verify actual privileges after apply.
