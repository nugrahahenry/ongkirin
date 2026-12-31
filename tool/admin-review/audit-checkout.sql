-- Run via the private local database socket. No buyer, invoice or provider IDs.
begin read only;
do $$
begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null then
    raise exception 'A5 socket required';
  end if;
end $$;

with recent as (
  select o.* from public.orders o join public.stores s on s.id=o.store_id
  where s.code='A5-SANDBOX' and s.is_demo and o.checkout_version=2
  order by o.created_at desc,o.id desc limit 5
)
select o.status, o.payment_status, o.fulfillment_review, o.subtotal, o.shipping_cost, o.total,
  o.total=o.subtotal+o.shipping_cost as balanced,
  (select count(*) from public.e3_payment_events e where e.order_id=o.id and e.result='applied'
     and e.observed_status in ('capture','settlement') and e.gross_amount=o.total) as applied_success,
  exists(select from public.e3_payment_sessions s join public.payments p
    on p.order_id=s.order_id and p.transaction_id=s.provider_transaction_id
    where s.order_id=o.id and s.state='terminal' and p.status='paid') as terminal_paid,
  (select sum(quantity) from public.order_items where order_id=o.id) as ordered,
  (select sum(quantity) from public.e3_inventory_reservations
    where order_id=o.id and status='consumed') as consumed,
  (select sum(quantity) from public.e3_cart_claims
    where order_id=o.id and resolution='consumed') as cart_consumed,
  exists(select from public.e3_checkout_requests
    where order_id=o.id and checkout_source='cart' and not active_cart_claim) as claim_closed,
  exists(select from ongkirin_admin.demo_order_cohort c
    join review_local.store_scope sc on sc.batch=c.fixture_run
    where c.order_id=o.id and sc.store_id=o.store_id) as in_admin,
  (select count(*) from review_local.fulfillment_events f
    where f.order_id=o.id and f.action='ship' and f.actor<>o.user_id) as shipped_by_operator,
  (select count(*) from review_local.fulfillment_events f
    where f.order_id=o.id and f.action='receive' and f.actor=o.user_id) as received_by_owner
from recent o order by o.created_at desc,o.id desc;
commit;
