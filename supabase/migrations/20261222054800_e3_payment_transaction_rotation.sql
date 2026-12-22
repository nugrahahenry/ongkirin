-- Candidate follow-up to migration 021. Apply only after owner approval and disposable validation.
-- Retryable attempts may rotate provider transaction IDs before a payment settles.

-- REVIEW CANDIDATE, NOT A REMOTE MIGRATION.
-- Requires 001-020. The caller must verify the Midtrans response and derive
-- event_hash from the canonical verified fields before invoking this RPC.
-- No raw provider payload is accepted or persisted here.

create index if not exists e3_payment_events_order_idx
  on public.e3_payment_events (order_id, received_at desc);

create or replace function public.apply_verified_payment_v2(
  p_order_id uuid,
  p_event_hash text,
  p_provider_transaction_id text,
  p_observed_status text,
  p_gross_amount bigint,
  p_fraud_status text,
  p_currency text,
  p_environment text,
  p_terminal_nonpayable boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_order public.orders%rowtype;
  current_session public.e3_payment_sessions%rowtype;
  current_event public.e3_payment_events%rowtype;
  current_payment public.payments%rowtype;
  current_product public.products%rowtype;
  current_cart public.cart_items%rowtype;
  line record;
  claim record;
  normalized_hash text;
  normalized_transaction_id text;
  normalized_status text;
  normalized_fraud_status text;
  normalized_currency text;
  normalized_environment text;
  mapped_payment_status text;
  reservation_ok boolean := true;
  cart_preserved boolean := false;
  is_paid_event boolean := false;
  is_terminal_event boolean := false;
begin
  normalized_hash := lower(trim(coalesce(p_event_hash, '')));
  normalized_transaction_id := nullif(trim(coalesce(p_provider_transaction_id, '')), '');
  normalized_status := lower(trim(coalesce(p_observed_status, '')));
  normalized_fraud_status := lower(trim(coalesce(p_fraud_status, '')));
  normalized_currency := upper(trim(coalesce(p_currency, '')));
  normalized_environment := lower(trim(coalesce(p_environment, '')));

  if p_order_id is null or normalized_hash !~ '^[0-9a-f]{64}$'
     or p_gross_amount is null or p_gross_amount <= 0
     or normalized_status = '' or normalized_currency = ''
     or normalized_environment = '' then
    raise exception using errcode = '22023', message = 'E3_INVALID_PAYMENT_EVENT';
  end if;

  -- Insert the event before locking the order. A retry of the same verified
  -- event returns the recorded outcome without touching inventory again.
  insert into public.e3_payment_events (
    order_id, event_hash, provider_transaction_id, observed_status, gross_amount
  ) values (
    p_order_id, normalized_hash, normalized_transaction_id,
    normalized_status, p_gross_amount
  ) on conflict (event_hash) do nothing;
  if not found then
    select * into current_event
    from public.e3_payment_events
    where event_hash = normalized_hash
    for update;
    -- A capture or settlement that was reviewed only because the old
    -- transaction ID was still attached to a retryable session may be
    -- replayed after this migration. All provider fields must still match the
    -- locked event and the current verified response.
    if current_event.order_id = p_order_id
       and current_event.result = 'review_required'
       and current_event.observed_status in ('capture', 'settlement')
       and current_event.gross_amount = p_gross_amount
       and current_event.provider_transaction_id = normalized_transaction_id
       and normalized_status = current_event.observed_status
       and normalized_fraud_status = 'accept' then
      null;
    else
      return jsonb_build_object(
        'result', 'duplicate',
        'order_id', current_event.order_id,
        'event_hash', current_event.event_hash,
        'event_result', current_event.result
      );
    end if;
  end if;

  select * into current_order
  from public.orders
  where id = p_order_id
  for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'E3_ORDER_NOT_FOUND';
  end if;

  select * into current_session
  from public.e3_payment_sessions
  where order_id = p_order_id
  for update;
  if not found then
    update public.e3_payment_events
    set processed_at = now(), result = 'review_required'
    where event_hash = normalized_hash;
    update public.orders
    set fulfillment_review = true, updated_at = now()
    where id = p_order_id;
    return jsonb_build_object(
      'result', 'review_required', 'reason', 'E3_PAYMENT_SESSION_MISSING',
      'order_id', p_order_id, 'event_hash', normalized_hash
    );
  end if;

  if current_order.checkout_version <> 2
     or normalized_currency <> 'IDR'
     or normalized_environment <> 'sandbox'
     or p_gross_amount <> current_order.total
     or (normalized_transaction_id is null
         and normalized_status in ('settlement', 'capture', 'deny', 'cancel', 'expire', 'failure'))
     or (current_order.payment_status = 'paid'
         and current_session.provider_transaction_id is not null
         and normalized_transaction_id is distinct from current_session.provider_transaction_id) then
    update public.e3_payment_events
    set processed_at = now(), result = 'review_required'
    where event_hash = normalized_hash;
    update public.orders
    set fulfillment_review = true, updated_at = now()
    where id = p_order_id and checkout_version = 2;
    update public.e3_payment_sessions
    set provider_status = left(normalized_status, 64),
        next_check_at = now(), updated_at = now()
    where order_id = p_order_id;
    return jsonb_build_object(
      'result', 'review_required', 'reason', 'E3_PAYMENT_CONTEXT_MISMATCH',
      'order_id', p_order_id, 'event_hash', normalized_hash
    );
  end if;

  select * into current_payment
  from public.payments
  where order_id = p_order_id and provider = 'midtrans'
  for update;
  if found and current_payment.status = 'paid'
     and current_payment.transaction_id is not null
     and normalized_transaction_id is distinct from current_payment.transaction_id then
    update public.e3_payment_events
    set processed_at = now(), result = 'review_required'
    where event_hash = normalized_hash;
    update public.orders
    set fulfillment_review = true, updated_at = now()
    where id = p_order_id;
    update public.e3_payment_sessions
    set provider_status = left(normalized_status, 64),
        next_check_at = now(), updated_at = now()
    where order_id = p_order_id;
    return jsonb_build_object(
      'result', 'review_required', 'reason', 'E3_PROVIDER_TRANSACTION_MISMATCH',
      'order_id', p_order_id, 'event_hash', normalized_hash
    );
  end if;

  is_paid_event := normalized_status in ('settlement', 'capture')
    and normalized_fraud_status = 'accept';
  -- Midtrans Snap may emit failed attempts before the same merchant order settles.
  is_terminal_event := p_terminal_nonpayable
    and normalized_status = 'expire';

  if normalized_status in ('settlement', 'capture')
     and normalized_fraud_status <> 'accept' then
    update public.e3_payment_events
    set processed_at = now(), result = 'review_required'
    where event_hash = normalized_hash;
    update public.orders
    set fulfillment_review = true, updated_at = now()
    where id = p_order_id;
    update public.e3_payment_sessions
    set provider_status = left(normalized_status, 64),
        next_check_at = now(), updated_at = now()
    where order_id = p_order_id;
    return jsonb_build_object(
      'result', 'review_required', 'reason', 'E3_FRAUD_STATUS_NOT_ACCEPTED',
      'order_id', p_order_id, 'event_hash', normalized_hash
    );
  end if;

  if p_terminal_nonpayable and not is_terminal_event then
    update public.e3_payment_events
    set processed_at = now(), result = 'review_required'
    where event_hash = normalized_hash;
    update public.orders
    set fulfillment_review = true, updated_at = now()
    where id = p_order_id;
    return jsonb_build_object(
      'result', 'review_required', 'reason', 'E3_INVALID_TERMINAL_FLAG',
      'order_id', p_order_id, 'event_hash', normalized_hash
    );
  end if;

  -- A later verified settlement cannot re-run fulfillment for an order that
  -- already reached paid. Keep any existing review flag and ledger state.
  -- Unpaid retryable attempts may use a fresh provider transaction ID.
  if is_paid_event and current_order.payment_status = 'paid' then
    update public.e3_payment_sessions
    set state = 'terminal',
        provider_transaction_id = coalesce(normalized_transaction_id, provider_transaction_id),
        provider_status = left(normalized_status, 64),
        lease_until = null, next_check_at = null, updated_at = now()
    where order_id = p_order_id;
    update public.e3_payment_events
    set processed_at = now(), result = 'applied'
    where event_hash = normalized_hash;
    return jsonb_build_object(
      'result', 'applied', 'already_paid', true, 'order_id', p_order_id,
      'event_hash', normalized_hash
    );
  end if;

  if not is_paid_event and not is_terminal_event
     and normalized_status not in (
       'pending', 'deny', 'cancel', 'failure',
       'refund', 'partial_refund', 'chargeback'
     ) then
    update public.e3_payment_events
    set processed_at = now(), result = 'review_required'
    where event_hash = normalized_hash;
    update public.orders
    set fulfillment_review = true, updated_at = now()
    where id = p_order_id;
    update public.e3_payment_sessions
    set provider_status = left(normalized_status, 64),
        next_check_at = now(), updated_at = now()
    where order_id = p_order_id;
    return jsonb_build_object(
      'result', 'review_required', 'reason', 'E3_UNKNOWN_PROVIDER_STATUS',
      'order_id', p_order_id, 'event_hash', normalized_hash
    );
  end if;

  if is_paid_event then
    if current_order.payment_status in ('failed', 'expired', 'refunded')
       or current_order.status = 'cancelled' then
      update public.e3_payment_events
      set processed_at = now(), result = 'review_required'
      where event_hash = normalized_hash;
      update public.orders
      set fulfillment_review = true, updated_at = now()
      where id = p_order_id;
      return jsonb_build_object(
        'result', 'review_required', 'reason', 'E3_PAID_AFTER_TERMINAL_ORDER',
        'order_id', p_order_id, 'event_hash', normalized_hash
      );
    end if;

    if current_order.payment_status <> 'paid' then
      -- Check the complete reservation ledger before changing any product.
      if exists (
        select 1 from public.order_items
        where order_id = p_order_id and product_id is null
      ) then
        reservation_ok := false;
      end if;
      if reservation_ok and exists (
        select 1
        from (
          select product_id, sum(quantity)::integer as quantity
          from public.order_items
          where order_id = p_order_id
          group by product_id
        ) lines
        full join (
          select product_id, quantity
          from public.e3_inventory_reservations
          where order_id = p_order_id and status = 'held'
        ) holds using (product_id)
        where lines.product_id is null
           or holds.product_id is null
           or lines.quantity <> holds.quantity
      ) then
        reservation_ok := false;
      end if;

      if reservation_ok then
        for line in
          select r.product_id, r.quantity
          from public.e3_inventory_reservations r
          where r.order_id = p_order_id and r.status = 'held'
          order by r.product_id
        loop
          select * into current_product
          from public.products
          where id = line.product_id
          for update;
          if not found or current_product.stock < line.quantity
             or current_product.reserved_stock < line.quantity then
            reservation_ok := false;
            exit;
          end if;
        end loop;
      end if;

      if reservation_ok then
        for line in
          select r.product_id, r.quantity
          from public.e3_inventory_reservations r
          where r.order_id = p_order_id and r.status = 'held'
          order by r.product_id
        loop
          update public.products
          set stock = stock - line.quantity,
              reserved_stock = reserved_stock - line.quantity,
              updated_at = now()
          where id = line.product_id;
          update public.e3_inventory_reservations
          set status = 'consumed', resolved_at = now()
          where order_id = p_order_id and product_id = line.product_id
            and status = 'held';
        end loop;
      end if;
    end if;

    insert into public.payments (
      order_id, provider, transaction_id, status, paid_at, raw_response
    ) values (
      p_order_id, 'midtrans', normalized_transaction_id, 'paid', now(), null
    ) on conflict (order_id, provider) do update set
      transaction_id = coalesce(excluded.transaction_id, public.payments.transaction_id),
      status = 'paid',
      paid_at = coalesce(public.payments.paid_at, excluded.paid_at);

    update public.e3_payment_sessions
    set state = 'terminal',
        provider_transaction_id = coalesce(normalized_transaction_id, provider_transaction_id),
        provider_status = left(normalized_status, 64),
        lease_until = null, next_check_at = null, updated_at = now()
    where order_id = p_order_id;
    update public.invoices
    set status = 'paid'
    where order_id = p_order_id;
    update public.orders
    set payment_status = 'paid',
        status = case when status = 'pending' then 'processing' else status end,
        fulfillment_review = not reservation_ok,
        updated_at = now()
    where id = p_order_id;

    if reservation_ok then
      for claim in
        select * from public.e3_cart_claims
        where order_id = p_order_id and resolution = 'pending'
        order by product_id
        for update
      loop
        select * into current_cart
        from public.cart_items
        where id = claim.cart_item_id
        for update;
        if found and current_cart.user_id = current_order.user_id
           and current_cart.product_id = claim.product_id
           and current_cart.checkout_generation = claim.checkout_generation
           and current_cart.quantity >= claim.quantity then
          if current_cart.quantity = claim.quantity then
            delete from public.cart_items where id = current_cart.id;
          else
            update public.cart_items
            set quantity = quantity - claim.quantity, updated_at = now()
            where id = current_cart.id;
          end if;
          update public.e3_cart_claims
          set resolution = 'consumed'
          where order_id = p_order_id and product_id = claim.product_id;
        else
          cart_preserved := true;
          update public.e3_cart_claims
          set resolution = 'preserved'
          where order_id = p_order_id and product_id = claim.product_id;
        end if;
      end loop;
    else
      update public.e3_cart_claims
      set resolution = 'preserved'
      where order_id = p_order_id and resolution = 'pending';
      cart_preserved := exists (
        select 1 from public.e3_cart_claims
        where order_id = p_order_id and resolution = 'preserved'
      );
    end if;
    update public.e3_checkout_requests
    set active_cart_claim = false
    where order_id = p_order_id;

    update public.e3_payment_events
    set processed_at = now(), result = case when reservation_ok
      then 'applied' else 'review_required' end
    where event_hash = normalized_hash;
    return jsonb_build_object(
      'result', case when reservation_ok then 'applied' else 'review_required' end,
      'order_id', p_order_id, 'event_hash', normalized_hash,
      'cart_preserved', cart_preserved, 'fulfillment_review', not reservation_ok
    );
  end if;

  if is_terminal_event then
    if current_order.payment_status = 'paid' then
      update public.e3_payment_events
      set processed_at = now(), result = 'ignored'
      where event_hash = normalized_hash;
      return jsonb_build_object(
        'result', 'ignored', 'reason', 'E3_PAID_ORDER_NOT_REGRESSED',
        'order_id', p_order_id, 'event_hash', normalized_hash
      );
    end if;

    if exists (
      select 1 from public.e3_inventory_reservations r
      join public.products p on p.id = r.product_id
      where r.order_id = p_order_id and r.status = 'held'
        and p.reserved_stock < r.quantity
    ) then
      update public.e3_payment_events
      set processed_at = now(), result = 'review_required'
      where event_hash = normalized_hash;
      update public.orders
      set fulfillment_review = true, updated_at = now()
      where id = p_order_id;
      return jsonb_build_object(
        'result', 'review_required', 'reason', 'E3_RESERVATION_RELEASE_MISMATCH',
        'order_id', p_order_id, 'event_hash', normalized_hash
      );
    end if;

    for line in
      select r.product_id, r.quantity
      from public.e3_inventory_reservations r
      where r.order_id = p_order_id and r.status = 'held'
      order by r.product_id
    loop
      update public.products
      set reserved_stock = reserved_stock - line.quantity, updated_at = now()
      where id = line.product_id;
      update public.e3_inventory_reservations
      set status = 'released', resolved_at = now()
      where order_id = p_order_id and product_id = line.product_id
        and status = 'held';
    end loop;
    update public.e3_cart_claims
    set resolution = 'released'
    where order_id = p_order_id and resolution = 'pending';
    update public.e3_checkout_requests
    set active_cart_claim = false
    where order_id = p_order_id;

    mapped_payment_status := case normalized_status
      when 'expire' then 'expired'
      else 'failed'
    end;
    insert into public.payments (
      order_id, provider, transaction_id, status, paid_at, raw_response
    ) values (
      p_order_id, 'midtrans', normalized_transaction_id, mapped_payment_status, null, null
    ) on conflict (order_id, provider) do update set
      transaction_id = coalesce(excluded.transaction_id, public.payments.transaction_id),
      status = case when public.payments.status = 'paid'
        then public.payments.status else excluded.status end;
    update public.invoices
    set status = 'cancelled'
    where order_id = p_order_id;
    update public.orders
    set payment_status = mapped_payment_status,
        status = 'cancelled',
        fulfillment_review = false,
        updated_at = now()
    where id = p_order_id;
    update public.e3_payment_sessions
    set state = 'terminal',
        provider_transaction_id = coalesce(normalized_transaction_id, provider_transaction_id),
        provider_status = left(normalized_status, 64),
        lease_until = null, next_check_at = null, updated_at = now()
    where order_id = p_order_id;
    update public.e3_payment_events
    set processed_at = now(), result = 'applied'
    where event_hash = normalized_hash;
    return jsonb_build_object(
      'result', 'applied', 'order_id', p_order_id,
      'event_hash', normalized_hash, 'payment_status', mapped_payment_status
    );
  end if;

  -- Pending and retryable provider observations are recorded for polling,
  -- but never release a reservation or change the order payment state. A
  -- deny, cancel, or failure can precede a later successful settlement for
  -- the same Midtrans merchant order.
  update public.e3_payment_sessions
  set provider_transaction_id = coalesce(normalized_transaction_id, provider_transaction_id),
      provider_status = left(normalized_status, 64),
      next_check_at = case when normalized_status = 'pending' then now() + interval '1 minute' else now() end,
      updated_at = now()
  where order_id = p_order_id;
  update public.e3_payment_events
  set processed_at = now(), result = 'ignored'
  where event_hash = normalized_hash;
  return jsonb_build_object(
    'result', 'ignored', 'order_id', p_order_id,
    'event_hash', normalized_hash, 'provider_status', normalized_status
  );
end;
$$;

revoke all on function public.apply_verified_payment_v2(uuid,text,text,text,bigint,text,text,text,boolean)
  from public, anon, authenticated;
grant execute on function public.apply_verified_payment_v2(uuid,text,text,text,bigint,text,text,text,boolean)
  to service_role;

