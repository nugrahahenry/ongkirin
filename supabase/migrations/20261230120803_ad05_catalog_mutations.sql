-- A3 local demo catalog mutations. No operator grants or environment changes.
alter table ongkirin_admin.operator_capabilities
  drop constraint operator_capabilities_operation_check,
  add constraint operator_capabilities_operation_check check (operation in (
    'ADM-CAP', 'ADM-STORES', 'ADM-PROFILE', 'ADM-METRICS-P', 'ADM-CATALOG-L',
    'ADM-STOCK', 'ADM-CREATE', 'ADM-EDIT', 'ADM-ACTIVE'
  ));

-- One immutable receipt per successful request. Keep free text out of the audit.
create table ongkirin_admin.catalog_audit (
  correlation_id uuid primary key default gen_random_uuid(),
  operator_id uuid not null,
  operation text not null check (operation in ('ADM-CREATE','ADM-EDIT','ADM-ACTIVE')),
  product_id uuid not null,
  request_target uuid generated always as
    (case when operation <> 'ADM-CREATE' then product_id end) stored,
  idempotency_key uuid not null,
  fingerprint bytea not null,
  expected_revision bigint,
  revision bigint not null,
  fields text[] not null,
  reason text check (reason in ('publish','archive')),
  is_active boolean not null,
  applied_at timestamptz not null default clock_timestamp(),
  check ((operation = 'ADM-CREATE') = (expected_revision is null)),
  check (revision > expected_revision),
  unique nulls not distinct (operator_id, operation, request_target, idempotency_key)
);
alter table ongkirin_admin.catalog_audit enable row level security;
revoke all on ongkirin_admin.catalog_audit from public, anon, authenticated, service_role;

-- Serialize demo bundle membership with archive. A link added after archive
-- must recheck both products once it acquires their locks.
create function ongkirin_admin.guard_bundle_dependency()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if exists (select 1 from public.products where id = new.component_product_id and is_demo) then
    perform id from public.products where id in (new.bundle_product_id, new.component_product_id)
      order by id for update;
    if exists (select 1 from public.products where id = new.bundle_product_id and is_active)
       and not exists (select 1 from public.products where id = new.component_product_id and is_active) then
      raise exception using errcode = '23514', message = 'Inactive demo component';
    end if;
  end if;
  return new;
end;
$$;
revoke all on function ongkirin_admin.guard_bundle_dependency()
  from public, anon, authenticated, service_role;
create trigger ad05_bundle_dependency before insert or update of component_product_id, bundle_product_id
on public.bundle_items for each row execute function ongkirin_admin.guard_bundle_dependency();

create function ongkirin_admin.catalog_write_v1(
  p_user_id uuid, p_session_id uuid, p_operation text, p_product_id uuid,
  p_expected_revision text, p_idempotency_key uuid, p_fields jsonb
)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  op text := regexp_replace(p_operation, '-GET$', '');
  preparing boolean := p_operation <> op;
  session_until timestamptz;
  grants_found integer;
  product public.products%rowtype;
  previous bigint;
  fingerprint bytea;
  result ongkirin_admin.catalog_audit%rowtype;
  outcome text;
  categories jsonb;
  field text;
  allowed text[] := array['name','description','category_id','price','weight_grams','unit_label'];
  invalid constant jsonb := '{"outcome":"invalid_request"}';
  conflict constant jsonb := '{"outcome":"catalog_conflict"}';
  missing constant jsonb := '{"outcome":"not_found"}';
begin
  select s.not_after into session_until
  from auth.sessions s join auth.users u on u.id = s.user_id
  where s.id = p_session_id and s.user_id = p_user_id
    and (s.not_after is null or s.not_after > clock_timestamp())
    and (u.banned_until is null or u.banned_until <= clock_timestamp())
  for share of s, u;
  if not found then return jsonb_build_object('outcome','auth_required'); end if;

  if op is null or op not in ('ADM-CREATE','ADM-EDIT','ADM-ACTIVE') then return invalid; end if;
  perform 1 from public.profiles p join auth.users u on p.id = u.id
  join ongkirin_admin.operator_capabilities c on c.operator_id = p.id
  where p.id = p_user_id and p.role = 'admin' and u.email_confirmed_at is not null
    and c.operation in ('ADM-CATALOG-L', op)
  order by c.operation for share of p, c;
  get diagnostics grants_found = row_count;
  if grants_found <> 2 then
    return jsonb_build_object('outcome','forbidden');
  end if;
  if (op = 'ADM-CREATE') <> (p_product_id is null)
     or jsonb_typeof(p_fields) is distinct from 'object' then return invalid; end if;

  if preparing then
    if p_fields <> '{}' or p_expected_revision is not null or p_idempotency_key is not null then
      return invalid;
    end if;
    if p_product_id is not null then
      select * into product from public.products
      where id = p_product_id and is_demo and not is_bundle for share;
      if not found then return missing; end if;
      select revision into strict previous from ongkirin_admin.product_revisions where product_id=p_product_id;
    end if;
    select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name)
      order by sort_order, name, id),'[]') into categories from public.product_categories where is_active;
    return jsonb_build_object('outcome','ready','as_of',to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'),
      'data',jsonb_build_object('categories',categories,'product',
        case when p_product_id is not null then jsonb_build_object(
          'id',product.id,'name',product.name,'description',product.description,
          'category_id',product.category_id,'unit_label',product.unit_label,'price',product.price,
          'weight_grams',product.weight_grams,'revision',previous::text,'is_active',product.is_active
        ) end));
  end if;

  if p_idempotency_key is null or p_fields = '{}' then return invalid; end if;
  if op = 'ADM-CREATE' then
    allowed := allowed || array['sku','slug'];
    if p_expected_revision is not null
       or not (p_fields ?& array['name','sku','slug','price','weight_grams','category_id','unit_label'])
       or (p_fields->>'sku') !~ '^[A-Z0-9_-]{3,40}$'
       or (p_fields->>'slug') !~ '^[a-z0-9]+(-[a-z0-9]+)*$'
       or length(p_fields->>'slug') > 120 then return invalid; end if;
  elsif p_expected_revision is null or p_expected_revision !~ '^[1-9][0-9]{0,18}$' then
    return invalid;
  end if;
  if op = 'ADM-ACTIVE' then
    if p_fields not in ('{"is_active":true,"reason":"publish"}'::jsonb,
                        '{"is_active":false,"reason":"archive"}'::jsonb) then return invalid; end if;
  else
    if (p_fields - allowed) <> '{}' then return invalid; end if;
    for field in select jsonb_object_keys(p_fields) loop
      if field in ('price','weight_grams') then
        if jsonb_typeof(p_fields->field) <> 'number' or p_fields->>field !~ '^[0-9]{1,16}$'
           or (p_fields->>field)::numeric > 9007199254740991
           or (field = 'weight_grams' and (p_fields->>field)::numeric not between 1 and 2147483647)
        then return invalid; end if;
      elsif jsonb_typeof(p_fields->field) <> 'string'
        or (field <> 'description' and btrim(p_fields->>field) = '')
        or length(p_fields->>field) > (case field when 'description' then 2000
             when 'unit_label' then 40 else 160 end) then return invalid;
      end if;
    end loop;
  end if;
  fingerprint := sha256(convert_to(jsonb_build_array(p_expected_revision,p_fields)::text,'UTF8'));

  if op = 'ADM-CREATE' then
    -- No row exists yet. Serialize retries for this actor and create key.
    perform pg_advisory_xact_lock(hashtextextended(p_user_id::text || p_idempotency_key::text, 0));
  else
    select * into product from public.products
    where id = p_product_id and is_demo and not is_bundle for update;
    if not found then return missing; end if;
  end if;
  if session_until <= clock_timestamp() then return jsonb_build_object('outcome','auth_required'); end if;
  select * into result from ongkirin_admin.catalog_audit a
  where a.operator_id = p_user_id and a.operation = op and a.idempotency_key = p_idempotency_key
    and a.request_target is not distinct from p_product_id;
  if found then
    if result.fingerprint <> fingerprint then return conflict; end if;
    outcome := 'replayed';
  else
    if p_product_id is not null then
      select revision into strict previous from ongkirin_admin.product_revisions where product_id=p_product_id;
      if previous::text <> p_expected_revision then return conflict; end if;
    end if;
    if p_fields ? 'category_id' then
      perform 1 from public.product_categories
      where id = (p_fields->>'category_id')::uuid and is_active for share;
      if not found then return invalid; end if;
    end if;

    if op = 'ADM-CREATE' then
      if exists (select 1 from public.products
        where upper(sku) = p_fields->>'sku' or lower(slug) = p_fields->>'slug') then
        return jsonb_build_object('outcome','identity_conflict');
      end if;
      insert into public.products(sku,slug,name,description,category_id,price,weight_grams,unit_label,
        stock,is_demo,is_active,is_bundle)
      values (p_fields->>'sku',p_fields->>'slug',p_fields->>'name',coalesce(p_fields->>'description',''),
        (p_fields->>'category_id')::uuid,(p_fields->>'price')::bigint,
        (p_fields->>'weight_grams')::integer,p_fields->>'unit_label',0,true,false,false)
      returning * into product;
    elsif op = 'ADM-EDIT' then
      if product.is_active and coalesce((p_fields->>'price')::bigint,product.price) = 0 then return invalid; end if;
      update public.products set
        name = coalesce(p_fields->>'name',name),
        description = coalesce(p_fields->>'description',description),
        unit_label = coalesce(p_fields->>'unit_label',unit_label),
        category_id = coalesce((p_fields->>'category_id')::uuid,category_id),
        price = coalesce((p_fields->>'price')::bigint,price),
        weight_grams = coalesce((p_fields->>'weight_grams')::integer,weight_grams)
      where id = p_product_id returning * into product;
    else
      if product.is_active = (p_fields->>'is_active')::boolean then return conflict; end if;
      if product.is_active then
        if product.reserved_stock > 0 or exists (
          select 1 from public.e3_inventory_reservations where product_id=product.id and status='held'
        ) or exists (
          select 1 from public.bundle_items b join public.products parent on parent.id=b.bundle_product_id
          where b.component_product_id=product.id and parent.is_active
        ) then return jsonb_build_object('outcome','dependency_conflict'); end if;
      else
        perform 1 from public.product_categories where id=product.category_id and is_active for share;
        if not found or product.price not between 1 and 9007199254740991
           or coalesce(product.weight_grams,0) <= 0 or btrim(product.name) = ''
           or nullif(btrim(product.sku),'') is null or nullif(btrim(product.slug),'') is null
        then return jsonb_build_object('outcome','incomplete_product'); end if;
      end if;
      update public.products set is_active = not is_active where id=p_product_id returning * into product;
    end if;

    insert into ongkirin_admin.catalog_audit(
      operator_id,operation,product_id,idempotency_key,fingerprint,expected_revision,revision,
      fields,reason,is_active
    )
    select p_user_id,op,product.id,p_idempotency_key,fingerprint,previous,r.revision,
      array(select jsonb_object_keys(p_fields)),p_fields->>'reason',product.is_active
    from ongkirin_admin.product_revisions r where r.product_id=product.id
    returning * into strict result;
    outcome := 'applied';
  end if;
  return jsonb_build_object('outcome','ready','as_of',to_char(result.applied_at at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'),
    'data',jsonb_build_object('outcome',outcome,'correlation_id',result.correlation_id,
      'revision',result.revision::text,'authoritative_row',
      jsonb_build_object('id',result.product_id,'is_active',result.is_active)));
exception
  when unique_violation then return jsonb_build_object('outcome','identity_conflict');
  when invalid_text_representation or numeric_value_out_of_range then return invalid;
end;
$$;

create function public.admin_catalog_write_v1(
  p_user_id uuid, p_session_id uuid, p_operation text, p_product_id uuid,
  p_expected_revision text, p_idempotency_key uuid, p_fields jsonb
)
returns jsonb language sql security invoker set search_path = ''
as $$
  select ongkirin_admin.catalog_write_v1(
    p_user_id,p_session_id,p_operation,p_product_id,p_expected_revision,p_idempotency_key,p_fields
  );
$$;
revoke all on function ongkirin_admin.catalog_write_v1(uuid,uuid,text,uuid,text,uuid,jsonb),
  public.admin_catalog_write_v1(uuid,uuid,text,uuid,text,uuid,jsonb)
  from public,anon,authenticated,service_role;
grant execute on function ongkirin_admin.catalog_write_v1(uuid,uuid,text,uuid,text,uuid,jsonb),
  public.admin_catalog_write_v1(uuid,uuid,text,uuid,text,uuid,jsonb) to service_role;
