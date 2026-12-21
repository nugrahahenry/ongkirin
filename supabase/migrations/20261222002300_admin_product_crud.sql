-- Admin product CRUD (CRUD Barang).
-- Requires migrations 001–022. Additive: no existing table, policy, or grant is
-- changed. Catalog writes stay server-only; these RPCs are executable by
-- service_role only and are called by the `admin-products` Edge Function after
-- it has verified the caller's access token. Each RPC re-checks that the actor
-- is a confirmed admin, so a leaked service call without an admin actor fails.
--
-- Errors are raised with a stable machine code in MESSAGE (ADMIN_*), which the
-- Edge Function maps to HTTP status codes.

create table public.admin_product_audit (
  id bigint generated always as identity primary key,
  actor_id uuid not null,
  action text not null check (action in ('create', 'update', 'archive', 'delete')),
  product_id uuid not null,
  changes jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index admin_product_audit_product_idx on public.admin_product_audit(product_id, created_at desc);
alter table public.admin_product_audit enable row level security;
revoke all on table public.admin_product_audit from public, anon, authenticated;
grant all on table public.admin_product_audit to service_role;

-- Same rule as public.is_admin(), but for an explicit actor id supplied by the
-- trusted Edge Function instead of auth.uid().
create or replace function public.admin_assert_actor(p_actor uuid)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if p_actor is null or not exists (
    select 1 from public.profiles p
    join auth.users u on u.id = p.id
    where p.id = p_actor
      and p.role = 'admin'
      and u.email_confirmed_at is not null
      and u.email is not null
  ) then
    raise exception using errcode = 'P0001', message = 'ADMIN_FORBIDDEN';
  end if;
end;
$$;

create or replace function public.admin_product_json(p public.products)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', p.id,
    'sku', p.sku,
    'name', p.name,
    'slug', p.slug,
    'description', p.description,
    'price', p.price,
    'stock', p.stock,
    'reserved_stock', p.reserved_stock,
    'available_stock', p.stock - p.reserved_stock,
    'image_url', p.image_url,
    'category_id', p.category_id,
    'weight_grams', p.weight_grams,
    'unit_label', p.unit_label,
    'length_cm', p.length_cm,
    'width_cm', p.width_cm,
    'height_cm', p.height_cm,
    'is_bundle', p.is_bundle,
    'is_demo', p.is_demo,
    'is_active', p.is_active,
    'created_at', p.created_at,
    'updated_at', p.updated_at
  );
$$;

create or replace function public.admin_slugify(p_text text)
returns text
language sql
immutable
set search_path = ''
as $$
  select nullif(trim(both '-' from regexp_replace(lower(coalesce(p_text, '')), '[^a-z0-9]+', '-', 'g')), '');
$$;

-- Validates one field from a JSON payload and returns it as text, or raises.
-- Kept internal: only the admin RPCs below call it.
create or replace function public.admin_validate_product_fields(p_data jsonb, p_is_create boolean)
returns void
language plpgsql
stable
set search_path = ''
as $$
declare
  allowed constant text[] := array[
    'sku', 'name', 'slug', 'description', 'price', 'stock', 'image_url', 'category_id',
    'weight_grams', 'unit_label', 'length_cm', 'width_cm', 'height_cm', 'is_active', 'is_bundle'
  ];
  k text;
  v jsonb;
begin
  if p_data is null or jsonb_typeof(p_data) <> 'object' then
    raise exception using errcode = 'P0001', message = 'ADMIN_INVALID_PAYLOAD';
  end if;
  for k in select jsonb_object_keys(p_data) loop
    if not (k = any(allowed)) then
      raise exception using errcode = 'P0001', message = 'ADMIN_INVALID_FIELD', detail = k;
    end if;
    if k = 'is_bundle' and not p_is_create then
      raise exception using errcode = 'P0001', message = 'ADMIN_INVALID_FIELD', detail = k;
    end if;
  end loop;

  if p_is_create then
    foreach k in array array['name', 'price', 'stock', 'weight_grams', 'category_id'] loop
      if not (p_data ? k) or jsonb_typeof(p_data -> k) = 'null' then
        raise exception using errcode = 'P0001', message = 'ADMIN_MISSING_FIELD', detail = k;
      end if;
    end loop;
  end if;

  -- name: non-empty text up to 120 chars
  if p_data ? 'name' then
    v := p_data -> 'name';
    if jsonb_typeof(v) <> 'string' or length(trim(v #>> '{}')) = 0 or length(trim(v #>> '{}')) > 120 then
      raise exception using errcode = 'P0001', message = 'ADMIN_INVALID_FIELD', detail = 'name';
    end if;
  end if;
  -- integer fields
  foreach k in array array['price', 'stock', 'weight_grams'] loop
    if p_data ? k then
      v := p_data -> k;
      if jsonb_typeof(v) <> 'number' or (v #>> '{}')::numeric <> trunc((v #>> '{}')::numeric)
         or (v #>> '{}')::numeric < (case when k = 'weight_grams' then 1 else 0 end)
         or (v #>> '{}')::numeric > (case k when 'price' then 1000000000 when 'stock' then 1000000 else 100000 end) then
        raise exception using errcode = 'P0001', message = 'ADMIN_INVALID_FIELD', detail = k;
      end if;
    end if;
  end loop;
  -- optional positive dimensions
  foreach k in array array['length_cm', 'width_cm', 'height_cm'] loop
    if p_data ? k and jsonb_typeof(p_data -> k) <> 'null' then
      v := p_data -> k;
      if jsonb_typeof(v) <> 'number' or (v #>> '{}')::numeric <= 0 or (v #>> '{}')::numeric > 1000 then
        raise exception using errcode = 'P0001', message = 'ADMIN_INVALID_FIELD', detail = k;
      end if;
    end if;
  end loop;
  -- optional text fields
  foreach k in array array['sku', 'slug', 'description', 'image_url', 'unit_label'] loop
    if p_data ? k and jsonb_typeof(p_data -> k) <> 'null' then
      if jsonb_typeof(p_data -> k) <> 'string'
         or length(p_data ->> k) > (case k when 'description' then 5000 when 'image_url' then 2048 else 120 end) then
        raise exception using errcode = 'P0001', message = 'ADMIN_INVALID_FIELD', detail = k;
      end if;
    end if;
  end loop;
  if p_data ? 'slug' and jsonb_typeof(p_data -> 'slug') = 'string'
     and (p_data ->> 'slug') !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then
    raise exception using errcode = 'P0001', message = 'ADMIN_INVALID_FIELD', detail = 'slug';
  end if;
  if p_data ? 'image_url' and jsonb_typeof(p_data -> 'image_url') = 'string'
     and length(trim(p_data ->> 'image_url')) > 0
     and (p_data ->> 'image_url') !~ '^https://' then
    raise exception using errcode = 'P0001', message = 'ADMIN_INVALID_FIELD', detail = 'image_url';
  end if;
  foreach k in array array['is_active', 'is_bundle'] loop
    if p_data ? k and jsonb_typeof(p_data -> k) <> 'boolean' then
      raise exception using errcode = 'P0001', message = 'ADMIN_INVALID_FIELD', detail = k;
    end if;
  end loop;
  if p_data ? 'category_id' then
    if jsonb_typeof(p_data -> 'category_id') <> 'string'
       or (p_data ->> 'category_id') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       or not exists (select 1 from public.product_categories c
                      where c.id = (p_data ->> 'category_id')::uuid and c.is_active) then
      raise exception using errcode = 'P0001', message = 'ADMIN_INVALID_FIELD', detail = 'category_id';
    end if;
  end if;
end;
$$;

-- READ (list): includes inactive products unless p_include_inactive = false.
create or replace function public.admin_list_products(
  p_actor uuid,
  p_search text default null,
  p_include_inactive boolean default true,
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
  pattern text := '%' || replace(replace(replace(coalesce(trim(p_search), ''), '\', '\\'), '%', '\%'), '_', '\_') || '%';
  lim integer := least(greatest(coalesce(p_limit, 50), 1), 200);
  off integer := greatest(coalesce(p_offset, 0), 0);
  total bigint;
  items jsonb;
begin
  perform public.admin_assert_actor(p_actor);
  select count(*) into total from public.products p
  where (p_include_inactive or p.is_active)
    and (p.name ilike pattern or coalesce(p.sku, '') ilike pattern or p.slug ilike pattern);
  select coalesce(jsonb_agg(public.admin_product_json(x) order by x.created_at desc, x.id), '[]'::jsonb)
  into items
  from (
    select p.* from public.products p
    where (p_include_inactive or p.is_active)
      and (p.name ilike pattern or coalesce(p.sku, '') ilike pattern or p.slug ilike pattern)
    order by p.created_at desc, p.id
    limit lim offset off
  ) x;
  return jsonb_build_object('items', items, 'total', total, 'limit', lim, 'offset', off);
end;
$$;

-- READ (one)
create or replace function public.admin_get_product(p_actor uuid, p_product_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  rec public.products;
begin
  perform public.admin_assert_actor(p_actor);
  select * into rec from public.products where id = p_product_id;
  if not found then
    raise exception using errcode = 'P0001', message = 'ADMIN_NOT_FOUND';
  end if;
  return public.admin_product_json(rec);
end;
$$;

-- CREATE
create or replace function public.admin_create_product(p_actor uuid, p_data jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  base_slug text;
  final_slug text;
  suffix integer := 1;
  rec public.products;
begin
  perform public.admin_assert_actor(p_actor);
  perform public.admin_validate_product_fields(p_data, true);

  base_slug := coalesce(nullif(p_data ->> 'slug', ''), public.admin_slugify(p_data ->> 'name'), 'produk');
  final_slug := base_slug;
  if not (p_data ? 'slug') or jsonb_typeof(p_data -> 'slug') = 'null' then
    while exists (select 1 from public.products where slug = final_slug) loop
      suffix := suffix + 1;
      final_slug := base_slug || '-' || suffix;
    end loop;
  end if;

  begin
    insert into public.products (
      sku, name, slug, description, price, stock, image_url, category_id,
      weight_grams, unit_label, length_cm, width_cm, height_cm, is_active, is_bundle, is_demo
    ) values (
      nullif(trim(p_data ->> 'sku'), ''),
      trim(p_data ->> 'name'),
      final_slug,
      coalesce(p_data ->> 'description', ''),
      (p_data ->> 'price')::bigint,
      (p_data ->> 'stock')::integer,
      nullif(trim(p_data ->> 'image_url'), ''),
      (p_data ->> 'category_id')::uuid,
      (p_data ->> 'weight_grams')::integer,
      nullif(trim(p_data ->> 'unit_label'), ''),
      (p_data ->> 'length_cm')::numeric,
      (p_data ->> 'width_cm')::numeric,
      (p_data ->> 'height_cm')::numeric,
      coalesce((p_data ->> 'is_active')::boolean, true),
      coalesce((p_data ->> 'is_bundle')::boolean, false),
      false
    )
    returning * into rec;
  exception when unique_violation then
    raise exception using errcode = 'P0001', message = 'ADMIN_DUPLICATE', detail = 'sku_or_slug';
  end;

  insert into public.admin_product_audit(actor_id, action, product_id, changes)
  values (p_actor, 'create', rec.id, p_data);
  return public.admin_product_json(rec);
end;
$$;

-- UPDATE (partial). p_expected_updated_at enables optimistic concurrency: when
-- given and the row changed since the admin loaded it, ADMIN_CONFLICT is raised.
create or replace function public.admin_update_product(
  p_actor uuid,
  p_product_id uuid,
  p_data jsonb,
  p_expected_updated_at timestamptz default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_row public.products;
  rec public.products;
begin
  perform public.admin_assert_actor(p_actor);
  perform public.admin_validate_product_fields(p_data, false);
  if p_data = '{}'::jsonb then
    raise exception using errcode = 'P0001', message = 'ADMIN_EMPTY_UPDATE';
  end if;

  -- Lock the row so a concurrent checkout reservation cannot interleave.
  select * into current_row from public.products where id = p_product_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'ADMIN_NOT_FOUND';
  end if;
  if p_expected_updated_at is not null and current_row.updated_at <> p_expected_updated_at then
    raise exception using errcode = 'P0001', message = 'ADMIN_CONFLICT';
  end if;
  if p_data ? 'stock' and (p_data ->> 'stock')::integer < current_row.reserved_stock then
    raise exception using errcode = 'P0001', message = 'ADMIN_STOCK_BELOW_RESERVED',
      detail = current_row.reserved_stock::text;
  end if;

  begin
    update public.products p set
      sku = case when p_data ? 'sku' then nullif(trim(p_data ->> 'sku'), '') else p.sku end,
      name = case when p_data ? 'name' then trim(p_data ->> 'name') else p.name end,
      slug = case when p_data ? 'slug' and jsonb_typeof(p_data -> 'slug') = 'string' then p_data ->> 'slug' else p.slug end,
      description = case when p_data ? 'description' then coalesce(p_data ->> 'description', '') else p.description end,
      price = case when p_data ? 'price' then (p_data ->> 'price')::bigint else p.price end,
      stock = case when p_data ? 'stock' then (p_data ->> 'stock')::integer else p.stock end,
      image_url = case when p_data ? 'image_url' then nullif(trim(p_data ->> 'image_url'), '') else p.image_url end,
      category_id = case when p_data ? 'category_id' then (p_data ->> 'category_id')::uuid else p.category_id end,
      weight_grams = case when p_data ? 'weight_grams' then (p_data ->> 'weight_grams')::integer else p.weight_grams end,
      unit_label = case when p_data ? 'unit_label' then nullif(trim(p_data ->> 'unit_label'), '') else p.unit_label end,
      length_cm = case when p_data ? 'length_cm' then (p_data ->> 'length_cm')::numeric else p.length_cm end,
      width_cm = case when p_data ? 'width_cm' then (p_data ->> 'width_cm')::numeric else p.width_cm end,
      height_cm = case when p_data ? 'height_cm' then (p_data ->> 'height_cm')::numeric else p.height_cm end,
      is_active = case when p_data ? 'is_active' then (p_data ->> 'is_active')::boolean else p.is_active end
    where p.id = p_product_id
    returning * into rec;
  exception when unique_violation then
    raise exception using errcode = 'P0001', message = 'ADMIN_DUPLICATE', detail = 'sku_or_slug';
  end;

  insert into public.admin_product_audit(actor_id, action, product_id, changes)
  values (p_actor, 'update', rec.id, p_data);
  return public.admin_product_json(rec);
end;
$$;

-- DELETE. Default is a soft delete (archive: is_active = false), which keeps
-- order history, reservations, and bundle links intact. p_hard = true removes
-- the row only when nothing transactional references it.
create or replace function public.admin_delete_product(p_actor uuid, p_product_id uuid, p_hard boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  rec public.products;
begin
  perform public.admin_assert_actor(p_actor);
  select * into rec from public.products where id = p_product_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'ADMIN_NOT_FOUND';
  end if;

  if not coalesce(p_hard, false) then
    update public.products set is_active = false where id = p_product_id returning * into rec;
    insert into public.admin_product_audit(actor_id, action, product_id) values (p_actor, 'archive', rec.id);
    return jsonb_build_object('deleted', false, 'archived', true, 'product', public.admin_product_json(rec));
  end if;

  if rec.reserved_stock > 0
     or exists (select 1 from public.order_items where product_id = p_product_id)
     or exists (select 1 from public.e3_inventory_reservations where product_id = p_product_id)
     or exists (select 1 from public.bundle_items
                where bundle_product_id = p_product_id or component_product_id = p_product_id) then
    raise exception using errcode = 'P0001', message = 'ADMIN_PRODUCT_IN_USE';
  end if;

  delete from public.products where id = p_product_id;
  insert into public.admin_product_audit(actor_id, action, product_id) values (p_actor, 'delete', p_product_id);
  return jsonb_build_object('deleted', true, 'archived', false, 'id', p_product_id);
end;
$$;

-- Service-only execution. The Edge Function is the only caller.
revoke all on function public.admin_assert_actor(uuid) from public, anon, authenticated;
revoke all on function public.admin_product_json(public.products) from public, anon, authenticated;
revoke all on function public.admin_slugify(text) from public, anon, authenticated;
revoke all on function public.admin_validate_product_fields(jsonb, boolean) from public, anon, authenticated;
revoke all on function public.admin_list_products(uuid, text, boolean, integer, integer) from public, anon, authenticated;
revoke all on function public.admin_get_product(uuid, uuid) from public, anon, authenticated;
revoke all on function public.admin_create_product(uuid, jsonb) from public, anon, authenticated;
revoke all on function public.admin_update_product(uuid, uuid, jsonb, timestamptz) from public, anon, authenticated;
revoke all on function public.admin_delete_product(uuid, uuid, boolean) from public, anon, authenticated;

grant execute on function public.admin_list_products(uuid, text, boolean, integer, integer) to service_role;
grant execute on function public.admin_get_product(uuid, uuid) to service_role;
grant execute on function public.admin_create_product(uuid, jsonb) to service_role;
grant execute on function public.admin_update_product(uuid, uuid, jsonb, timestamptz) to service_role;
grant execute on function public.admin_delete_product(uuid, uuid, boolean) to service_role;
