-- Purchase history: fulfillment lifecycle + status timeline.
--
-- Before this migration a paid order stopped at 'processing' forever: nothing
-- could move it to 'shipped' or 'completed', there was no tracking number, and
-- the buyer had no timeline. The Flutter history tabs "Dikirim"/"Selesai"
-- could never fill.
--
--   processing --(admin, resi)--> shipped --(buyer confirms | 7-day auto)--> completed
--
-- * orders.tracking_number / shipped_at / completed_at / cancelled_at
-- * order_status_events: append-only timeline, written by a trigger so every
--   existing path (commit, Midtrans reconciliation, expiry) is captured
--   without touching those functions. Owner-only read.
-- * admin_list_orders / admin_mark_order_shipped (service_role, admin actor)
-- * confirm_order_received (buyer, own shipped order only)
-- * complete_stale_shipments_v2 (service_role, for pg_cron)

alter table public.orders
  add column if not exists tracking_number text,
  add column if not exists shipped_at timestamptz,
  add column if not exists completed_at timestamptz,
  add column if not exists cancelled_at timestamptz;

alter table public.orders drop constraint if exists orders_tracking_number_format;
alter table public.orders add constraint orders_tracking_number_format
  check (tracking_number is null or tracking_number ~ '^[A-Za-z0-9-]{4,40}$');

create table if not exists public.order_status_events (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  status text not null,
  payment_status text not null,
  actor text not null default 'system' check (actor in ('system', 'admin', 'buyer')),
  note text check (note is null or length(note) <= 120),
  created_at timestamptz not null default clock_timestamp()
);
create index if not exists order_status_events_order_idx
  on public.order_status_events (order_id, created_at);

alter table public.order_status_events enable row level security;
revoke all on table public.order_status_events from public, anon, authenticated;
grant select on table public.order_status_events to authenticated;
grant all on table public.order_status_events to service_role;
drop policy if exists order_status_events_own_read on public.order_status_events;
create policy order_status_events_own_read on public.order_status_events
  for select to authenticated
  using (exists (
    select 1 from public.orders o
    where o.id = order_status_events.order_id and o.user_id = (select auth.uid())
  ));

-- Who did what (admin ids are kept out of the buyer-visible timeline).
create table if not exists public.admin_order_audit (
  id uuid primary key default gen_random_uuid(),
  actor uuid not null,
  order_id uuid not null references public.orders(id) on delete cascade,
  action text not null,
  detail jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
alter table public.admin_order_audit enable row level security;
revoke all on table public.admin_order_audit from public, anon, authenticated;
grant all on table public.admin_order_audit to service_role;

-- Lifecycle timestamps, stamped for every writer.
create or replace function public.order_lifecycle_timestamps()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status is distinct from old.status then
    if new.status = 'shipped' then new.shipped_at := coalesce(new.shipped_at, now()); end if;
    if new.status = 'completed' then new.completed_at := coalesce(new.completed_at, now()); end if;
    if new.status = 'cancelled' then new.cancelled_at := coalesce(new.cancelled_at, now()); end if;
  end if;
  return new;
end;
$$;

drop trigger if exists orders_lifecycle_timestamps on public.orders;
create trigger orders_lifecycle_timestamps
  before update of status on public.orders
  for each row execute function public.order_lifecycle_timestamps();

-- Timeline writer. Callers may set ongkirin.actor / ongkirin.note
-- (transaction-local) to label the event; default actor is 'system'.
create or replace function public.log_order_status_event()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  event_actor text := coalesce(nullif(current_setting('ongkirin.actor', true), ''), 'system');
  event_note text := nullif(current_setting('ongkirin.note', true), '');
begin
  if event_actor not in ('system', 'admin', 'buyer') then
    event_actor := 'system';
  end if;
  if tg_op = 'INSERT'
     or new.status is distinct from old.status
     or new.payment_status is distinct from old.payment_status then
    insert into public.order_status_events (order_id, status, payment_status, actor, note)
    values (new.id, new.status, new.payment_status, event_actor, left(event_note, 120));
  end if;
  return null;
end;
$$;

drop trigger if exists orders_log_status_event on public.orders;
create trigger orders_log_status_event
  after insert or update of status, payment_status on public.orders
  for each row execute function public.log_order_status_event();

-- Backfill: give every existing order a starting point and its current state.
insert into public.order_status_events (order_id, status, payment_status, actor, note, created_at)
select o.id, 'pending', 'pending', 'system', 'backfill', o.created_at
from public.orders o
where not exists (select 1 from public.order_status_events e where e.order_id = o.id);
insert into public.order_status_events (order_id, status, payment_status, actor, note, created_at)
select o.id, o.status, o.payment_status, 'system', 'backfill', greatest(o.updated_at, o.created_at + interval '1 second')
from public.orders o
where (o.status <> 'pending' or o.payment_status <> 'pending')
  and not exists (
    select 1 from public.order_status_events e
    where e.order_id = o.id and e.status = o.status and e.payment_status = o.payment_status
  );

-- ---------------------------------------------------------------- admin ----

create or replace function public.admin_list_orders(
  p_actor uuid,
  p_status text default 'processing',
  p_limit integer default 50,
  p_offset integer default 0
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  lim integer := greatest(1, least(coalesce(p_limit, 50), 200));
  off integer := greatest(0, coalesce(p_offset, 0));
  wanted text := nullif(trim(coalesce(p_status, '')), '');
  result_items jsonb;
  total_count bigint;
begin
  perform public.admin_assert_actor(p_actor);
  if wanted is not null and wanted not in ('pending', 'processing', 'shipped', 'completed', 'cancelled') then
    raise exception using errcode = 'P0001', message = 'ADMIN_INVALID_FIELD', detail = 'status';
  end if;

  select count(*) into total_count
  from public.orders o
  where wanted is null or o.status = wanted;

  select coalesce(jsonb_agg(row_json order by created_at, id), '[]'::jsonb) into result_items
  from (
    select o.created_at, o.id, jsonb_build_object(
      'id', o.id,
      'invoice_number', o.invoice_number,
      'status', o.status,
      'payment_status', o.payment_status,
      'fulfillment_review', o.fulfillment_review,
      'created_at', o.created_at,
      'total', o.total,
      'courier_code', o.courier_code,
      'courier_name', o.courier_name,
      'courier_service', o.courier_service,
      'recipient_name', o.recipient_name,
      'recipient_phone', o.recipient_phone,
      'shipping_address', o.shipping_address,
      'store_name', o.store_name_snapshot,
      'weight_grams', o.weight_grams,
      'tracking_number', o.tracking_number,
      'shipped_at', o.shipped_at,
      'item_count', (select coalesce(sum(i.quantity), 0) from public.order_items i where i.order_id = o.id)
    ) as row_json
    from public.orders o
    where wanted is null or o.status = wanted
    order by o.created_at, o.id
    limit lim offset off
  ) page;

  return jsonb_build_object('items', result_items, 'total', total_count, 'limit', lim, 'offset', off);
end;
$$;

create or replace function public.admin_mark_order_shipped(
  p_actor uuid,
  p_order_id uuid,
  p_tracking_number text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  rec public.orders%rowtype;
  awb text := upper(trim(coalesce(p_tracking_number, '')));
begin
  perform public.admin_assert_actor(p_actor);
  if awb !~ '^[A-Z0-9-]{4,40}$' then
    raise exception using errcode = 'P0001', message = 'ADMIN_INVALID_FIELD', detail = 'tracking_number';
  end if;

  select * into rec from public.orders where id = p_order_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'ADMIN_ORDER_NOT_FOUND';
  end if;
  if rec.status = 'shipped' and rec.tracking_number = awb then
    return jsonb_build_object('order_id', rec.id, 'status', rec.status,
      'tracking_number', rec.tracking_number, 'shipped_at', rec.shipped_at, 'replayed', true);
  end if;
  if rec.status <> 'processing' or rec.payment_status <> 'paid' or rec.fulfillment_review then
    raise exception using errcode = 'P0001', message = 'ADMIN_ORDER_NOT_SHIPPABLE', detail = rec.status;
  end if;

  perform set_config('ongkirin.actor', 'admin', true);
  perform set_config('ongkirin.note', 'resi ' || awb, true);
  update public.orders
  set status = 'shipped', tracking_number = awb, updated_at = now()
  where id = rec.id
  returning * into rec;
  perform set_config('ongkirin.actor', '', true);
  perform set_config('ongkirin.note', '', true);

  insert into public.admin_order_audit (actor, order_id, action, detail)
  values (p_actor, rec.id, 'ship', jsonb_build_object('tracking_number', awb));

  return jsonb_build_object('order_id', rec.id, 'status', rec.status,
    'tracking_number', rec.tracking_number, 'shipped_at', rec.shipped_at, 'replayed', false);
end;
$$;

revoke all on function public.admin_list_orders(uuid, text, integer, integer) from public, anon, authenticated;
grant execute on function public.admin_list_orders(uuid, text, integer, integer) to service_role;
revoke all on function public.admin_mark_order_shipped(uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.admin_mark_order_shipped(uuid, uuid, text) to service_role;

-- ---------------------------------------------------------------- buyer ----

create or replace function public.confirm_order_received(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := auth.uid();
  rec public.orders%rowtype;
begin
  if caller is null then
    raise exception using errcode = '42501', message = 'AUTH_REQUIRED';
  end if;
  select * into rec from public.orders
  where id = p_order_id and user_id = caller
  for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'ORDER_NOT_FOUND';
  end if;
  if rec.status = 'completed' then
    return jsonb_build_object('order_id', rec.id, 'status', rec.status,
      'completed_at', rec.completed_at, 'replayed', true);
  end if;
  if rec.status <> 'shipped' then
    raise exception using errcode = 'P0001', message = 'ORDER_NOT_SHIPPED', detail = rec.status;
  end if;

  perform set_config('ongkirin.actor', 'buyer', true);
  perform set_config('ongkirin.note', 'pesanan diterima', true);
  update public.orders
  set status = 'completed', updated_at = now()
  where id = rec.id
  returning * into rec;
  perform set_config('ongkirin.actor', '', true);
  perform set_config('ongkirin.note', '', true);

  return jsonb_build_object('order_id', rec.id, 'status', rec.status,
    'completed_at', rec.completed_at, 'replayed', false);
end;
$$;

revoke all on function public.confirm_order_received(uuid) from public, anon;
grant execute on function public.confirm_order_received(uuid) to authenticated, service_role;

create or replace function public.complete_stale_shipments_v2(
  p_after interval default interval '7 days',
  p_limit integer default 100
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  completed_count integer;
begin
  if p_after is null or p_after < interval '1 day' then
    raise exception using errcode = '22023', message = 'INVALID_AUTO_COMPLETE_WINDOW';
  end if;
  perform set_config('ongkirin.actor', 'system', true);
  perform set_config('ongkirin.note', 'otomatis selesai', true);
  with due as (
    select id from public.orders
    where status = 'shipped' and shipped_at < now() - p_after
    order by shipped_at
    limit greatest(1, least(coalesce(p_limit, 100), 500))
    for update skip locked
  )
  update public.orders o
  set status = 'completed', updated_at = now()
  from due where o.id = due.id;
  get diagnostics completed_count = row_count;
  perform set_config('ongkirin.note', '', true);
  return jsonb_build_object('completed', completed_count);
end;
$$;

revoke all on function public.complete_stale_shipments_v2(interval, integer) from public, anon, authenticated;
grant execute on function public.complete_stale_shipments_v2(interval, integer) to service_role;
