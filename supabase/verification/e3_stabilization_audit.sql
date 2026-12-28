-- Read-only E3 stabilization audit.
-- Run with a trusted database role in SQL Editor. Every query should return
-- zero rows unless the comment says otherwise. This script never mutates data.

-- Idempotency ledger must map one user/key to exactly one quote and order.
select user_id, idempotency_key, count(*) as rows,
       count(distinct quote_id) as quotes, count(distinct order_id) as orders
from public.e3_checkout_requests
group by user_id, idempotency_key
having count(*) <> 1 or count(distinct quote_id) <> 1 or count(distinct order_id) <> 1;

-- Returns one metadata row. The checkout RPC must acquire its owner lock before the first request lookup.
with rpc as (
  select to_regprocedure('public.commit_checkout_v2(uuid,uuid,uuid)') as routine
), definition as (
  select routine, regexp_replace(lower(pg_get_functiondef(routine)), '\s+', ' ', 'g') as sql
  from rpc
)
select routine,
       coalesce(position('from public.profiles where id = p_user_id for update' in sql)
         between 1 and position('from public.e3_checkout_requests' in sql) - 1, false) as has_user_lock
from definition;

-- A quote and order are one-to-one in the checkout request ledger.
select quote_id, count(*) as request_count
from public.e3_checkout_requests
group by quote_id
having count(*) <> 1;

select order_id, count(*) as request_count
from public.e3_checkout_requests
group by order_id
having count(*) <> 1;

-- The request ledger must retain the exact quote hash that was committed.
select r.order_id, r.quote_id, r.request_hash, q.request_hash as quote_hash
from public.e3_checkout_requests r
join public.e3_checkout_quotes q on q.id = r.quote_id
where r.request_hash is distinct from q.request_hash;

-- Active cart claims must not coexist with another payable cart order.
select r1.user_id, r1.order_id as first_order_id, r2.order_id as second_order_id
from public.e3_checkout_requests r1
join public.e3_checkout_requests r2
  on r2.user_id = r1.user_id
 and r2.active_cart_claim
 and r2.order_id > r1.order_id
join public.orders o1 on o1.id = r1.order_id
join public.orders o2 on o2.id = r2.order_id
where r1.active_cart_claim
  and o1.status <> 'cancelled'
  and o1.payment_status not in ('failed', 'expired', 'refunded')
  and o2.status <> 'cancelled'
  and o2.payment_status not in ('failed', 'expired', 'refunded');

-- Every v2 order must have a coherent payment session and reservation ledger.
select o.id, o.invoice_number, o.status, o.payment_status
from public.orders o
left join public.e3_payment_sessions s on s.order_id = o.id
where o.checkout_version = 2
  and (s.order_id is null or s.merchant_order_id <> o.invoice_number);

-- Paid orders must agree across the terminal payment session, Midtrans payment and invoice.
select o.id, o.invoice_number, s.state as session_state, i.status as invoice_status,
       p.status as payment_record_status,
       coalesce(p.transaction_id = s.provider_transaction_id, false) as transaction_matches
from public.orders o
left join public.e3_payment_sessions s on s.order_id = o.id
left join public.invoices i on i.order_id = o.id
left join public.payments p on p.order_id = o.id and p.provider = 'midtrans'
where o.checkout_version = 2
  and o.payment_status = 'paid'
  and (s.state is distinct from 'terminal'
       or i.status is distinct from 'paid'
       or p.status is distinct from 'paid'
       or p.transaction_id is null
       or p.transaction_id is distinct from s.provider_transaction_id);

-- Paid, non-review orders must have consumed every held reservation.
select o.id, o.invoice_number, r.product_id, r.status, r.quantity
from public.orders o
join public.e3_inventory_reservations r on r.order_id = o.id
where o.checkout_version = 2
  and o.payment_status = 'paid'
  and not o.fulfillment_review
  and r.status <> 'consumed';

-- Reservation quantities must match order lines for held/consumed rows.
select r.order_id, r.product_id, r.quantity as reservation_quantity,
       coalesce(sum(i.quantity), 0)::integer as order_quantity
from public.e3_inventory_reservations r
left join public.order_items i
  on i.order_id = r.order_id and i.product_id = r.product_id
where r.status in ('held', 'consumed')
group by r.order_id, r.product_id, r.quantity
having r.quantity <> coalesce(sum(i.quantity), 0)::integer;

-- After payment, only an unchanged cart line is consumed. A changed line can be preserved.
select c.order_id, c.product_id, c.resolution, o.payment_status, r.active_cart_claim
from public.e3_cart_claims c
join public.orders o on o.id = c.order_id
join public.e3_checkout_requests r on r.order_id = c.order_id
where (o.payment_status = 'paid'
       and (c.resolution not in ('consumed', 'preserved') or r.active_cart_claim))
   or (o.payment_status in ('pending', 'failed')
       and r.active_cart_claim and c.resolution not in ('pending', 'preserved'));

-- Same payment event hash must never occur more than once.
select event_hash, count(*) as event_count
from public.e3_payment_events
group by event_hash
having count(*) <> 1;

-- Processed events must have a result and unprocessed events must not have one.
select id, order_id, event_hash, processed_at, result
from public.e3_payment_events
where (processed_at is null and result is not null)
   or (processed_at is not null and result is null);

-- Applied events also include expiry and historical terminal failure observations.
select e.id, e.order_id, e.observed_status, e.result, o.payment_status
from public.e3_payment_events e
join public.orders o on o.id = e.order_id
where e.result = 'applied'
  and case
    when e.observed_status in ('capture', 'settlement')
      then o.payment_status not in ('paid', 'refunded')
    when e.observed_status = 'expire'
      then o.payment_status not in ('expired', 'paid', 'refunded')
    when e.observed_status in ('deny', 'cancel', 'failure')
      then o.payment_status not in ('failed', 'paid', 'refunded')
    else true
  end;

-- Review stale holds manually. This is evidence only and does not release them.
select order_id, min(review_after) as due_at,
       count(*) as held_lines
from public.e3_inventory_reservations
where status = 'held' and review_after < now()
group by order_id
order by due_at;

-- Expected state summary for the reconciliation ledger.
select o.payment_status, o.status, r.status as reservation_status,
       e.result as latest_event_result, count(*) as rows
from public.orders o
left join public.e3_inventory_reservations r on r.order_id = o.id
left join lateral (
  select result
  from public.e3_payment_events e0
  where e0.order_id = o.id
  order by e0.received_at desc, e0.id desc
  limit 1
) e on true
where o.checkout_version = 2
group by o.payment_status, o.status, r.status, e.result
order by o.payment_status, o.status, r.status, e.result;
