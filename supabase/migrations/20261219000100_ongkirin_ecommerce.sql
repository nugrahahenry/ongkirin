-- Ongkirin e-commerce schema
-- PostgreSQL / Supabase migration
-- Safe to run on a new project. It does not drop existing objects.

create extension if not exists pgcrypto;

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = timezone('utc', now());
  return new;
end;
$$;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  phone text,
  role text not null default 'user' check (role in ('user', 'admin')),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  description text not null default '',
  price bigint not null check (price >= 0),
  stock integer not null default 0 check (stock >= 0),
  image_url text,
  is_active boolean not null default true,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.addresses (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  label text not null default 'Utama',
  recipient_name text not null,
  phone text not null,
  address_line text not null,
  district text,
  city text not null,
  province text not null,
  postal_code text,
  rajaongkir_location_id integer,
  latitude numeric(9, 6),
  longitude numeric(9, 6),
  is_default boolean not null default false,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.cart_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  quantity integer not null check (quantity > 0),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  unique (user_id, product_id)
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  invoice_number text not null unique,
  user_id uuid not null references public.profiles(id) on delete restrict,
  status text not null default 'pending'
    check (status in ('pending', 'paid', 'processing', 'shipped', 'completed', 'cancelled')),
  payment_status text not null default 'pending'
    check (payment_status in ('pending', 'paid', 'failed', 'expired', 'refunded')),
  subtotal bigint not null check (subtotal >= 0),
  shipping_cost bigint not null default 0 check (shipping_cost >= 0),
  total bigint not null check (total >= 0),
  origin_id integer,
  destination_id integer,
  weight_grams integer not null check (weight_grams > 0),
  courier_code text,
  courier_name text,
  courier_service text,
  courier_etd text,
  recipient_name text not null,
  recipient_phone text not null,
  shipping_address text not null,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  product_name text not null,
  unit_price bigint not null check (unit_price >= 0),
  quantity integer not null check (quantity > 0),
  subtotal bigint not null check (subtotal >= 0),
  created_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.shipping_quotes (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  courier_code text not null,
  courier_name text not null,
  service text not null,
  description text not null default '',
  cost bigint not null check (cost >= 0),
  etd text not null default '',
  is_selected boolean not null default false,
  created_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  provider text not null default 'midtrans',
  transaction_id text,
  snap_token text,
  payment_type text,
  status text not null default 'pending'
    check (status in ('pending', 'settlement', 'capture', 'paid', 'failed', 'expired', 'cancelled', 'refunded')),
  paid_at timestamptz,
  raw_response jsonb,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.invoices (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.orders(id) on delete cascade,
  invoice_number text not null unique,
  status text not null default 'unpaid'
    check (status in ('unpaid', 'paid', 'cancelled')),
  issued_at timestamptz not null default timezone('utc', now()),
  created_at timestamptz not null default timezone('utc', now())
);

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, full_name, phone)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    new.raw_user_meta_data ->> 'phone'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute procedure public.set_updated_at();

drop trigger if exists products_set_updated_at on public.products;
create trigger products_set_updated_at
  before update on public.products
  for each row execute procedure public.set_updated_at();

drop trigger if exists addresses_set_updated_at on public.addresses;
create trigger addresses_set_updated_at
  before update on public.addresses
  for each row execute procedure public.set_updated_at();

drop trigger if exists cart_items_set_updated_at on public.cart_items;
create trigger cart_items_set_updated_at
  before update on public.cart_items
  for each row execute procedure public.set_updated_at();

drop trigger if exists orders_set_updated_at on public.orders;
create trigger orders_set_updated_at
  before update on public.orders
  for each row execute procedure public.set_updated_at();

drop trigger if exists payments_set_updated_at on public.payments;
create trigger payments_set_updated_at
  before update on public.payments
  for each row execute procedure public.set_updated_at();

create index if not exists products_active_created_idx
  on public.products (is_active, created_at desc);
create index if not exists addresses_user_idx
  on public.addresses (user_id, is_default desc, created_at desc);
create index if not exists cart_items_user_idx
  on public.cart_items (user_id, created_at desc);
create index if not exists orders_user_created_idx
  on public.orders (user_id, created_at desc);
create index if not exists orders_payment_status_idx
  on public.orders (payment_status, status);
create index if not exists order_items_order_idx
  on public.order_items (order_id);
create index if not exists quotes_order_idx
  on public.shipping_quotes (order_id, is_selected desc);
create index if not exists payments_order_idx
  on public.payments (order_id, created_at desc);

alter table public.profiles enable row level security;
alter table public.products enable row level security;
alter table public.addresses enable row level security;
alter table public.cart_items enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.shipping_quotes enable row level security;
alter table public.payments enable row level security;
alter table public.invoices enable row level security;

drop policy if exists profiles_select_own on public.profiles;
create policy profiles_select_own on public.profiles
  for select using (id = auth.uid());

drop policy if exists profiles_admin_read on public.profiles;
create policy profiles_admin_read on public.profiles
  for select using (public.is_admin());

drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles
  for update using (id = auth.uid())
  with check (id = auth.uid() and role = 'user');

drop policy if exists profiles_admin_update on public.profiles;
create policy profiles_admin_update on public.profiles
  for update using (public.is_admin()) with check (public.is_admin());

drop policy if exists products_public_read on public.products;
create policy products_public_read on public.products
  for select using (is_active = true or public.is_admin());

drop policy if exists products_admin_insert on public.products;
create policy products_admin_insert on public.products
  for insert with check (public.is_admin());

drop policy if exists products_admin_update on public.products;
create policy products_admin_update on public.products
  for update using (public.is_admin()) with check (public.is_admin());

drop policy if exists products_admin_delete on public.products;
create policy products_admin_delete on public.products
  for delete using (public.is_admin());

drop policy if exists addresses_own_access on public.addresses;
create policy addresses_own_access on public.addresses
  for all using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists cart_items_own_access on public.cart_items;
create policy cart_items_own_access on public.cart_items
  for all using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists orders_own_read on public.orders;
create policy orders_own_read on public.orders
  for select using (user_id = auth.uid() or public.is_admin());

drop policy if exists order_items_own_read on public.order_items;
create policy order_items_own_read on public.order_items
  for select using (
    exists (
      select 1 from public.orders
      where orders.id = order_items.order_id
        and (orders.user_id = auth.uid() or public.is_admin())
    )
  );

drop policy if exists shipping_quotes_own_read on public.shipping_quotes;
create policy shipping_quotes_own_read on public.shipping_quotes
  for select using (
    exists (
      select 1 from public.orders
      where orders.id = shipping_quotes.order_id
        and (orders.user_id = auth.uid() or public.is_admin())
    )
  );

drop policy if exists payments_own_read on public.payments;
create policy payments_own_read on public.payments
  for select using (
    exists (
      select 1 from public.orders
      where orders.id = payments.order_id
        and (orders.user_id = auth.uid() or public.is_admin())
    )
  );

drop policy if exists invoices_own_read on public.invoices;
create policy invoices_own_read on public.invoices
  for select using (
    exists (
      select 1 from public.orders
      where orders.id = invoices.order_id
        and (orders.user_id = auth.uid() or public.is_admin())
    )
  );

grant usage on schema public to anon, authenticated, service_role;
grant select on public.products to anon, authenticated;
grant select, update on public.profiles to authenticated;
grant select, insert, update, delete on public.addresses to authenticated;
grant select, insert, update, delete on public.cart_items to authenticated;
grant select on public.orders to authenticated;
grant select on public.order_items to authenticated;
grant select on public.shipping_quotes to authenticated;
grant select on public.payments to authenticated;
grant select on public.invoices to authenticated;
grant all privileges on all tables in schema public to service_role;
grant all privileges on all sequences in schema public to service_role;
