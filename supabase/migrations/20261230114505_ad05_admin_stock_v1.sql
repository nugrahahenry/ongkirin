-- AD-05 A3. No operator is provisioned by this migration.
alter table ongkirin_admin.operator_capabilities
  drop constraint operator_capabilities_operation_check,
  add constraint operator_capabilities_operation_check check (operation in (
    'ADM-CAP', 'ADM-STORES', 'ADM-PROFILE', 'ADM-METRICS-P', 'ADM-CATALOG-L', 'ADM-STOCK'
  ));

-- Keep the revision out of the public product projection. E3 reservations,
-- consumption, release and catalog edits must invalidate an old stock form.
create table ongkirin_admin.product_revisions (
  product_id uuid primary key references public.products(id) on delete cascade,
  revision bigint generated always as identity
);

-- One committed row is both the immutable audit record and the retry receipt.
-- Store canonical typed fields so replay comparison does not depend on JSON order.
create table ongkirin_admin.stock_audit (
  operator_id uuid not null,
  product_id uuid not null,
  idempotency_key uuid not null,
  correlation_id uuid not null default gen_random_uuid() unique,
  reason text not null check (reason in ('restock', 'stocktake', 'damaged', 'correction')),
  expected_revision bigint not null,
  revision bigint not null check (revision > expected_revision),
  previous_stock integer not null,
  target_stock integer not null,
  reserved_stock integer not null check (reserved_stock between 0 and least(previous_stock, target_stock)),
  applied_at timestamptz not null default clock_timestamp(),
  primary key (operator_id, product_id, idempotency_key)
);

alter table ongkirin_admin.product_revisions enable row level security;
alter table ongkirin_admin.stock_audit enable row level security;
revoke all on ongkirin_admin.product_revisions, ongkirin_admin.stock_audit
  from public, anon, authenticated, service_role;
revoke all on sequence ongkirin_admin.product_revisions_revision_seq
  from public, anon, authenticated, service_role;

create function ongkirin_admin.track_product_revision()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.is_demo then
    insert into ongkirin_admin.product_revisions(product_id) values (new.id)
    on conflict (product_id) do update set revision = default;
  end if;
  return null;
end;
$$;
revoke all on function ongkirin_admin.track_product_revision()
  from public, anon, authenticated, service_role;

create trigger ad05_product_revision after insert or update on public.products
for each row execute function ongkirin_admin.track_product_revision();
insert into ongkirin_admin.product_revisions(product_id)
select id from public.products where is_demo on conflict do nothing;

create function ongkirin_admin.stock_v1(
  p_user_id uuid, p_session_id uuid, p_operation text, p_product_id uuid,
  p_target_stock integer, p_reason text, p_expected_revision text, p_idempotency_key uuid
)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  session_until timestamptz;
  product record;
  current_revision bigint;
  receipt ongkirin_admin.stock_audit%rowtype;
  action text;
  observed_at timestamptz;
  projection jsonb;
begin
  -- Validate authorization before looking up any product or retry receipt.
  select s.not_after into session_until
  from auth.sessions s join auth.users u on u.id = s.user_id
  where s.id = p_session_id and s.user_id = p_user_id
    and (s.not_after is null or s.not_after > clock_timestamp())
    and (u.banned_until is null or u.banned_until <= clock_timestamp())
  for share of s, u;
  if not found then return jsonb_build_object('outcome', 'auth_required'); end if;

  perform 1 from public.profiles p
  join auth.users u on p.id = u.id
  join ongkirin_admin.operator_capabilities c on c.operator_id = p.id
  where p.id = p_user_id and p.role = 'admin' and u.email_confirmed_at is not null
    and c.operation = 'ADM-STOCK'
  for share of p, c;
  if not found then return jsonb_build_object('outcome', 'forbidden'); end if;

  if p_product_id is null or p_operation is null
     or p_operation not in ('ADM-STOCK-GET', 'ADM-STOCK') then
    return jsonb_build_object('outcome', 'invalid_request');
  end if;

  if p_operation = 'ADM-STOCK-GET' then
    if num_nonnulls(p_target_stock, p_reason, p_expected_revision, p_idempotency_key) <> 0 then
      return jsonb_build_object('outcome', 'invalid_request');
    end if;
    select jsonb_build_object(
      'id', p.id, 'stock', p.stock, 'reserved_stock', p.reserved_stock,
      'available_qty', p.stock - p.reserved_stock, 'revision', r.revision::text
    ) into projection
    from public.products p join ongkirin_admin.product_revisions r on r.product_id = p.id
    where p.id = p_product_id and p.is_demo and not p.is_bundle;
    if not found then return jsonb_build_object('outcome', 'not_found'); end if;
    observed_at := statement_timestamp();
  else
    if p_target_stock is null or p_target_stock < 0 or p_idempotency_key is null
       or p_expected_revision is null or p_expected_revision !~ '^[1-9][0-9]{0,18}$'
       or p_reason is null or p_reason not in ('restock', 'stocktake', 'damaged', 'correction') then
      return jsonb_build_object('outcome', 'invalid_request');
    end if;

    -- Same row as commit_checkout_v2. Read the revision and receipt in NEW
    -- statements after waiting so the winner's committed changes are visible.
    select stock, reserved_stock into product from public.products
    where id = p_product_id and is_demo and not is_bundle for update;
    if not found then return jsonb_build_object('outcome', 'not_found'); end if;
    if session_until <= clock_timestamp() then
      return jsonb_build_object('outcome', 'auth_required');
    end if;

    select * into receipt from ongkirin_admin.stock_audit
    where operator_id = p_user_id and product_id = p_product_id and idempotency_key = p_idempotency_key;
    if found then
      if receipt.target_stock <> p_target_stock or receipt.reason <> p_reason
         or receipt.expected_revision::text <> p_expected_revision then
        return jsonb_build_object('outcome', 'conflict');
      end if;
      action := 'replayed';
    else
      select revision into strict current_revision from ongkirin_admin.product_revisions
      where product_id = p_product_id;
      if current_revision::text <> p_expected_revision or p_target_stock < product.reserved_stock
         or p_target_stock = product.stock
         or (p_reason = 'restock' and p_target_stock < product.stock)
         or (p_reason = 'damaged' and p_target_stock > product.stock) then
        return jsonb_build_object('outcome', 'conflict');
      end if;

      update public.products set stock = p_target_stock where id = p_product_id;
      insert into ongkirin_admin.stock_audit(
        operator_id, product_id, idempotency_key, reason, expected_revision, revision,
        previous_stock, target_stock, reserved_stock
      )
      select p_user_id, p_product_id, p_idempotency_key, p_reason, current_revision, r.revision,
        product.stock, p_target_stock, product.reserved_stock
      from ongkirin_admin.product_revisions r where r.product_id = p_product_id
      returning * into strict receipt;
      action := 'applied';
    end if;
    observed_at := receipt.applied_at;
    projection := jsonb_build_object(
      'outcome', action, 'correlation_id', receipt.correlation_id, 'revision', receipt.revision::text,
      'authoritative_row', jsonb_build_object(
        'id', receipt.product_id, 'stock', receipt.target_stock, 'reserved_stock', receipt.reserved_stock,
        'available_qty', receipt.target_stock - receipt.reserved_stock
      )
    );
  end if;
  return jsonb_build_object(
    'outcome', 'ready', 'data', projection,
    'as_of', to_char(observed_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"')
  );
end;
$$;

create function public.admin_stock_v1(
  p_user_id uuid, p_session_id uuid, p_operation text, p_product_id uuid,
  p_target_stock integer, p_reason text, p_expected_revision text, p_idempotency_key uuid
)
returns jsonb language sql security invoker set search_path = ''
as $$
  select ongkirin_admin.stock_v1(
    p_user_id, p_session_id, p_operation, p_product_id,
    p_target_stock, p_reason, p_expected_revision, p_idempotency_key
  );
$$;

revoke all on function ongkirin_admin.stock_v1(uuid,uuid,text,uuid,integer,text,text,uuid),
  public.admin_stock_v1(uuid,uuid,text,uuid,integer,text,text,uuid)
  from public, anon, authenticated, service_role;
grant execute on function ongkirin_admin.stock_v1(uuid,uuid,text,uuid,integer,text,text,uuid),
  public.admin_stock_v1(uuid,uuid,text,uuid,integer,text,text,uuid) to service_role;
