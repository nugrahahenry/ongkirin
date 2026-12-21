-- REVIEW CANDIDATE, NOT A REMOTE MIGRATION.
-- Requires 001–020 and the retryable reconciliation behavior from 021.
-- An unknown provider response must be retryable while the order remains
-- pending. An explicitly expired session remains terminal.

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

  if current_session.state = 'terminal' then
    return jsonb_build_object(
      'state', current_session.state,
      'lease_acquired', false,
      'order_id', current_order.id,
      'merchant_order_id', current_session.merchant_order_id,
      'generation', current_session.generation,
      'provider_status', current_session.provider_status,
      'next_check_at', current_session.next_check_at,
      'total', current_order.total,
      'retryable', false
    );
  end if;

  -- Provider timeout, malformed response, or a retryable failed attempt can
  -- be followed by another Snap attempt for the same merchant order.
  update public.e3_payment_sessions
  set state = 'creating',
      generation = current_session.generation + 1,
      lease_until = now() + interval '2 minutes',
      next_check_at = null,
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

revoke all on function public.claim_payment_session(uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.claim_payment_session(uuid, uuid)
  to service_role;
