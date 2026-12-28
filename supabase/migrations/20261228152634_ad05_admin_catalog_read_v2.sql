-- AD-05 A2. Install two demo catalog reads. Provisioning stays owner-managed.
alter table ongkirin_admin.operator_capabilities
  drop constraint operator_capabilities_operation_check,
  add constraint operator_capabilities_operation_check check (operation in (
    'ADM-CAP', 'ADM-STORES', 'ADM-PROFILE', 'ADM-METRICS-P', 'ADM-CATALOG-L'
  ));

create table ongkirin_admin.catalog_settings (
  singleton boolean primary key default true check (singleton),
  low_stock_threshold integer not null check (low_stock_threshold >= 0)
);

alter table ongkirin_admin.catalog_settings enable row level security;
revoke all on ongkirin_admin.catalog_settings from public, anon, authenticated, service_role;

create function ongkirin_admin.read_catalog_v2(
  p_user_id uuid,
  p_session_id uuid,
  p_operation text,
  p_category_id uuid,
  p_is_active boolean,
  p_limit integer,
  p_after_slug text,
  p_after_id uuid
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  snapshot_at timestamptz := statement_timestamp();
  threshold integer;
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

  if not exists (
    select 1
    from public.profiles p
    join auth.users u on u.id = p.id
    join ongkirin_admin.operator_capabilities c on c.operator_id = p.id
    where p.id = p_user_id and p.role = 'admin' and u.email_confirmed_at is not null
      and c.operation = p_operation
  ) then
    return jsonb_build_object('outcome', 'forbidden');
  end if;

  case p_operation
    when 'ADM-METRICS-P' then
      if p_category_id is not null or p_is_active is not null
         or p_after_slug is not null or p_after_id is not null or p_limit is distinct from 25 then
        return jsonb_build_object('outcome', 'invalid_request');
      end if;

      select low_stock_threshold into threshold from ongkirin_admin.catalog_settings;
      select jsonb_build_object(
        'active_products', jsonb_build_object('status', 'ready', 'value', count(*)),
        'low_stock', case when threshold is null or
          count(*) filter (where p.stock < 0 or p.reserved_stock not between 0 and p.stock) > 0
          then jsonb_build_object('status', 'unavailable', 'value', null)
          else jsonb_build_object(
            'status', 'ready', 'value', count(*) filter (where p.stock - p.reserved_stock <= threshold)
          )
        end,
        'low_stock_threshold', threshold
      ) into projection
      from public.products p
      where p.is_demo is true and p.is_active is true;

    when 'ADM-CATALOG-L' then
      if p_limit is null or p_limit not between 1 and 50
         or (p_after_slug is null) <> (p_after_id is null) then
        return jsonb_build_object('outcome', 'invalid_request');
      end if;

      with candidates as materialized (
        select p.id, p.sku, p.slug, p.name, p.description, p.category_id,
               p.price, p.weight_grams, p.unit_label, p.image_url, p.stock, p.reserved_stock,
               p.is_active, p.is_bundle, p.is_demo
        from public.products p
        where p.is_demo is true
          and (p_category_id is null or p.category_id = p_category_id)
          and (p_is_active is null or p.is_active = p_is_active)
          and (p_after_id is null or (p.slug collate "C", p.id) > (p_after_slug collate "C", p_after_id))
        order by p.slug collate "C", p.id
        limit p_limit + 1
      ), page as materialized (
        select * from candidates order by slug collate "C", id limit p_limit
      )
      select jsonb_build_object(
        'items', coalesce((
          select jsonb_agg(jsonb_build_object(
            'id', id, 'sku', sku, 'slug', slug, 'name', name, 'description', description,
            'category_id', category_id,
            'price', case when price between 0 and 9007199254740991 then price end,
            'weight_grams', weight_grams, 'unit_label', unit_label,
            'image_url', null, 'stock', stock, 'reserved_stock', reserved_stock,
            'available_qty', case when stock >= 0 and reserved_stock between 0 and stock
              then stock - reserved_stock end,
            'is_active', is_active, 'is_bundle', is_bundle, 'is_demo', is_demo,
            'integrity_flags', array_remove(array[
              case when category_id is null then 'CATEGORY_MISSING' end,
              case when nullif(btrim(sku), '') is null then 'SKU_MISSING' end,
              case when weight_grams is null or weight_grams <= 0 then 'WEIGHT_MISSING' end,
              case when stock < 0 or reserved_stock not between 0 and stock then 'STOCK_INVALID' end,
              case when price not between 0 and 9007199254740991 then 'PRICE_INVALID' end,
              case when is_active and price = 0 then 'ACTIVE_PRICE_ZERO' end,
              case when nullif(btrim(image_url), '') is not null then 'IMAGE_UNAPPROVED' end
            ], null)
          ) order by slug collate "C", id) from page
        ), '[]'::jsonb),
        -- This anchor stays between SQL and Edge. The browser receives a signed cursor.
        'next_anchor', case when (select count(*) from candidates) > p_limit then (
          select jsonb_build_object('slug', slug, 'id', id)
          from page order by slug collate "C" desc, id desc limit 1
        ) end
      ) into projection;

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

revoke all on function ongkirin_admin.read_catalog_v2(uuid, uuid, text, uuid, boolean, integer, text, uuid)
  from public, anon, authenticated, service_role;
grant execute on function ongkirin_admin.read_catalog_v2(uuid, uuid, text, uuid, boolean, integer, text, uuid)
  to service_role;

create function public.admin_catalog_read_v2(
  p_user_id uuid,
  p_session_id uuid,
  p_operation text,
  p_category_id uuid,
  p_is_active boolean,
  p_limit integer,
  p_after_slug text,
  p_after_id uuid
)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select ongkirin_admin.read_catalog_v2(
    p_user_id, p_session_id, p_operation, p_category_id, p_is_active,
    p_limit, p_after_slug, p_after_id
  );
$$;

revoke all on function public.admin_catalog_read_v2(uuid, uuid, text, uuid, boolean, integer, text, uuid)
  from public, anon, authenticated, service_role;
grant execute on function public.admin_catalog_read_v2(uuid, uuid, text, uuid, boolean, integer, text, uuid)
  to service_role;
