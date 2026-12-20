-- REVIEW CANDIDATE, NOT A REMOTE MIGRATION.
-- Requires 001–018. Provider calls happen outside these database transactions.

create or replace function public.claim_payment_session(
  p_user_id uuid,
  p_order_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_order public.orders%rowtype;
  current_session public.e3_payment_sessions%rowtype;
begin
  if p_user_id is null or p_order_id is null then
    raise exception using errcode = '22023', message = 'E3_INVALID_PAYMENT_KEY';
  end if;

  select * into current_order
  from public.orders
  where id = p_order_id and user_id = p_user_id
  for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'E3_ORDER_NOT_FOUND';
  end if;
  if current_order.checkout_version <> 2
     or current_order.status <> 'pending'
     or current_order.payment_status <> 'pending' then
    raise exception using errcode = 'P0001', message = 'E3_ORDER_NOT_PAYABLE';
  end if;
  if not exists (
    select 1 from public.e3_inventory_reservations
    where order_id = current_order.id and status = 'held'
  ) then
    raise exception using errcode = 'P0001', message = 'E3_RESERVATION_MISSING';
  end if;

  select * into current_session
  from public.e3_payment_sessions
  where order_id = current_order.id
  for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'E3_PAYMENT_SESSION_MISSING';
  end if;

  if current_session.state = 'ready' then
    return jsonb_build_object(
      'state', current_session.state,
      'lease_acquired', false,
      'order_id', current_order.id,
      'merchant_order_id', current_session.merchant_order_id,
      'generation', current_session.generation,
      'token', current_session.snap_token,
      'redirect_url', current_session.redirect_url,
      'provider_expires_at', current_session.provider_expires_at,
      'total', current_order.total
    );
  end if;

  if current_session.state = 'creating' then
    if current_session.lease_until is not null and current_session.lease_until > now() then
      return jsonb_build_object(
        'state', current_session.state,
        'lease_acquired', false,
        'order_id', current_order.id,
        'merchant_order_id', current_session.merchant_order_id,
        'generation', current_session.generation,
        'lease_until', current_session.lease_until,
        'total', current_order.total,
        'retryable', true
      );
    end if;
    update public.e3_payment_sessions
    set state = 'unknown', lease_until = null, next_check_at = now(), updated_at = now()
    where order_id = current_order.id;
    return jsonb_build_object(
      'state', 'unknown',
      'lease_acquired', false,
      'order_id', current_order.id,
      'merchant_order_id', current_session.merchant_order_id,
      'generation', current_session.generation,
      'total', current_order.total,
      'retryable', true
    );
  end if;

  if current_session.state in ('unknown', 'terminal') then
    return jsonb_build_object(
      'state', current_session.state,
      'lease_acquired', false,
      'order_id', current_order.id,
      'merchant_order_id', current_session.merchant_order_id,
      'generation', current_session.generation,
      'provider_status', current_session.provider_status,
      'next_check_at', current_session.next_check_at,
      'total', current_order.total,
      'retryable', current_session.state = 'unknown'
    );
  end if;

  update public.e3_payment_sessions
  set state = 'creating',
      generation = current_session.generation + 1,
      lease_until = now() + interval '2 minutes',
      updated_at = now()
  where order_id = current_order.id;
  return jsonb_build_object(
    'state', 'creating',
    'lease_acquired', true,
    'order_id', current_order.id,
    'merchant_order_id', current_session.merchant_order_id,
    'generation', current_session.generation + 1,
    'lease_until', now() + interval '2 minutes',
    'total', current_order.total
  );
end;
$$;

create or replace function public.complete_payment_session(
  p_user_id uuid,
  p_order_id uuid,
  p_generation bigint,
  p_provider_transaction_id text,
  p_snap_token text,
  p_redirect_url text,
  p_provider_expires_at timestamptz default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_order public.orders%rowtype;
  current_session public.e3_payment_sessions%rowtype;
begin
  if p_user_id is null or p_order_id is null or p_generation is null
     or p_generation < 1 or length(trim(coalesce(p_snap_token, ''))) = 0
     or length(trim(coalesce(p_redirect_url, ''))) = 0 then
    raise exception using errcode = '22023', message = 'E3_INVALID_PAYMENT_RESULT';
  end if;
  if length(p_snap_token) > 8192 or length(p_redirect_url) > 2048
     or p_redirect_url !~ '^https://app\.sandbox\.midtrans\.com(/|$)' then
    raise exception using errcode = '22023', message = 'E3_INVALID_PAYMENT_URL';
  end if;

  select * into current_order
  from public.orders
  where id = p_order_id and user_id = p_user_id
  for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'E3_ORDER_NOT_FOUND';
  end if;
  select * into current_session
  from public.e3_payment_sessions
  where order_id = p_order_id
  for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'E3_PAYMENT_SESSION_MISSING';
  end if;
  if current_session.state = 'ready' then
    return jsonb_build_object(
      'state', 'ready', 'stale', true, 'order_id', p_order_id,
      'generation', current_session.generation, 'token', current_session.snap_token,
      'redirect_url', current_session.redirect_url
    );
  end if;
  if current_session.state <> 'creating' or current_session.generation <> p_generation then
    return jsonb_build_object(
      'state', current_session.state, 'stale', true, 'order_id', p_order_id,
      'generation', current_session.generation
    );
  end if;
  if current_order.status <> 'pending' or current_order.payment_status <> 'pending' then
    return jsonb_build_object(
      'state', current_session.state, 'stale', true, 'order_id', p_order_id,
      'generation', current_session.generation
    );
  end if;

  update public.e3_payment_sessions
  set state = 'ready',
      snap_token = trim(p_snap_token),
      redirect_url = trim(p_redirect_url),
      provider_transaction_id = nullif(trim(coalesce(p_provider_transaction_id, '')), ''),
      provider_expires_at = p_provider_expires_at,
      lease_until = null,
      next_check_at = null,
      updated_at = now()
  where order_id = p_order_id and generation = p_generation;
  return jsonb_build_object(
    'state', 'ready', 'stale', false, 'order_id', p_order_id,
    'generation', p_generation, 'token', trim(p_snap_token),
    'redirect_url', trim(p_redirect_url), 'provider_expires_at', p_provider_expires_at
  );
end;
$$;

create or replace function public.mark_payment_session_unknown(
  p_user_id uuid,
  p_order_id uuid,
  p_generation bigint,
  p_provider_status text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_session public.e3_payment_sessions%rowtype;
begin
  if p_user_id is null or p_order_id is null or p_generation is null or p_generation < 1 then
    raise exception using errcode = '22023', message = 'E3_INVALID_PAYMENT_KEY';
  end if;
  if not exists (select 1 from public.orders where id = p_order_id and user_id = p_user_id) then
    raise exception using errcode = 'P0001', message = 'E3_ORDER_NOT_FOUND';
  end if;
  select * into current_session
  from public.e3_payment_sessions
  where order_id = p_order_id
  for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'E3_PAYMENT_SESSION_MISSING';
  end if;
  if current_session.generation <> p_generation or current_session.state <> 'creating' then
    return jsonb_build_object(
      'state', current_session.state, 'stale', true, 'order_id', p_order_id,
      'generation', current_session.generation
    );
  end if;
  update public.e3_payment_sessions
  set state = 'unknown', lease_until = null, next_check_at = now() + interval '1 minute',
      provider_status = left(nullif(trim(coalesce(p_provider_status, '')), ''), 64), updated_at = now()
  where order_id = p_order_id and generation = p_generation;
  return jsonb_build_object(
    'state', 'unknown', 'stale', false, 'order_id', p_order_id,
    'generation', p_generation, 'retryable', true
  );
end;
$$;

revoke all on function public.claim_payment_session(uuid, uuid)
  from public, anon, authenticated;
revoke all on function public.complete_payment_session(uuid, uuid, bigint, text, text, text, timestamptz)
  from public, anon, authenticated;
revoke all on function public.mark_payment_session_unknown(uuid, uuid, bigint, text)
  from public, anon, authenticated;
grant execute on function public.claim_payment_session(uuid, uuid) to service_role;
grant execute on function public.complete_payment_session(uuid, uuid, bigint, text, text, text, timestamptz)
  to service_role;
grant execute on function public.mark_payment_session_unknown(uuid, uuid, bigint, text)
  to service_role;
