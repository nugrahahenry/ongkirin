-- Local A5, closed-loop store credit only. No cash-out, transfer or user top-up.
begin;
do $$ begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null then
    raise exception 'A5 socket required'; end if;
end $$;
create table if not exists review_local.evidence (
  order_id uuid not null references public.orders(id),
  purpose text not null check(purpose in ('cancel','complaint')),
  reason text not null,
  description text not null check(char_length(description) between 19 and 800 and
    regexp_count(description,'[[:alpha:]]{2,}')>=10),
  photo bytea not null check(octet_length(photo) between 128 and 393216
    and substring(photo from 1 for 3)=decode('ffd8ff','hex')
    and substring(photo from octet_length(photo)-1)=decode('ffd9','hex')),
  primary key(order_id,purpose)
);
create table if not exists review_local.wallet_accounts(
  owner_id uuid primary key references public.profiles(id),
  balance bigint not null default 0 check(balance between 0 and 9007199254740991)
);
create table if not exists review_local.wallet_entries(
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id),
  owner_id uuid not null references review_local.wallet_accounts(owner_id),
  kind text not null check(kind in ('refund','purchase')),
  amount bigint not null check(amount>0),
  created_at timestamptz not null default clock_timestamp(),
  unique(order_id,kind)
);
create index if not exists wallet_history on review_local.wallet_entries(owner_id,created_at desc,id desc);
alter table review_local.evidence enable row level security;
alter table review_local.wallet_accounts enable row level security;
alter table review_local.wallet_entries enable row level security;
revoke all on review_local.evidence, review_local.wallet_accounts, review_local.wallet_entries
 from public,anon,authenticated,service_role;

-- Used only in the same transaction as the locked Admin decision.
create or replace function review_local.credit_order(target uuid,purpose_code text)
returns void language plpgsql security invoker set search_path='' as $$
declare item public.orders;
begin
  select * into strict item from public.orders where id=target for update;
  if item.payment_status<>'paid' or item.fulfillment_review
    or not exists(select from review_local.evidence where order_id=target and purpose=purpose_code)
    or not exists(select from public.invoices where order_id=target and status='paid' and invoice_number=item.invoice_number)
    then raise exception using errcode='Z4100'; end if;
  insert into review_local.wallet_accounts(owner_id) values(item.user_id) on conflict do nothing;
  insert into review_local.wallet_entries(order_id,owner_id,kind,amount)
    values(target,item.user_id,'refund',item.total);
  update review_local.wallet_accounts set balance=balance+item.total where owner_id=item.user_id;
end $$;
revoke all on function review_local.credit_order(uuid,text) from public,anon,authenticated,service_role;

-- A real internal purchase has its own payment ledger and never forges Midtrans events.
create or replace view review_local.verified_sales with (security_invoker=true) as
select o.id as order_id, min(e.processed_at) as paid_at
from public.orders o join public.e3_payment_sessions s on s.order_id=o.id and s.merchant_order_id=o.invoice_number
join public.payments p on p.order_id=o.id and p.provider='midtrans' and p.status='paid'
  and p.transaction_id=s.provider_transaction_id
join public.e3_payment_events e on e.order_id=o.id and e.result='applied' and e.gross_amount=o.total
  and e.provider_transaction_id=s.provider_transaction_id and e.observed_status in ('capture','settlement')
  and e.processed_at is not null
where s.state='terminal' and s.provider_status in ('capture','settlement')
group by o.id,s.provider_status having bool_or(e.observed_status=s.provider_status)
union all
select o.id,w.created_at from public.orders o
join review_local.wallet_entries w on w.order_id=o.id and w.kind='purchase' and w.owner_id=o.user_id and w.amount=o.total
join public.e3_payment_sessions s on s.order_id=o.id and s.merchant_order_id=o.invoice_number
  and s.state='terminal' and s.provider_status='store_credit' and s.generation=0 and s.provider_transaction_id=w.id::text
join public.payments p on p.order_id=o.id and p.provider='ongkirin_balance' and p.status='paid' and p.transaction_id=w.id::text;
revoke all on review_local.verified_sales from public,anon,authenticated,service_role;

-- Called only after dispatch_request has taken the same order lock as
-- claim_payment_session and verified pristine generation 0 and held quantities.
create or replace function review_local.spend(target uuid,buyer uuid,expected bigint)
returns void language plpgsql security invoker set search_path='' as $$
declare
  item public.orders;
  row_item record;
  entry review_local.wallet_entries;
begin
  select * into strict item from public.orders where id=target and user_id=buyer for update;
  if expected is distinct from item.total or item.status<>'pending' or item.payment_status<>'pending'
    or item.fulfillment_review or not exists(select from public.e3_payment_sessions where order_id=target
      and generation=0 and state='not_started' and provider_transaction_id is null and snap_token is null)
    or exists(select from public.payments where order_id=target)
    or exists(select from public.e3_payment_events where order_id=target)
    or item.subtotal is distinct from (select sum(subtotal) from public.order_items where order_id=target)
    then raise exception using errcode='Z4100'; end if;
  -- Lock each cart line before its product, as checkout does. Never delete
  -- a replacement cart generation or silently settle an altered cart.
  for row_item in select * from public.e3_cart_claims where order_id=target order by product_id loop
    perform 1 from public.cart_items where id=row_item.cart_item_id and user_id=buyer
      and product_id=row_item.product_id and checkout_generation=row_item.checkout_generation
      and quantity>=row_item.quantity for update;
    if not found then raise exception using errcode='Z4100'; end if;
  end loop;
  for row_item in select * from public.e3_inventory_reservations where order_id=target order by product_id loop
    update public.products set stock=stock-row_item.quantity,reserved_stock=reserved_stock-row_item.quantity,
      updated_at=clock_timestamp() where id=row_item.product_id and is_demo and row_item.status='held'
      and stock>=row_item.quantity and reserved_stock>=row_item.quantity;
    if not found then raise exception using errcode='Z4100'; end if;
  end loop;
  if not found then raise exception using errcode='Z4100'; end if;
  update review_local.wallet_accounts set balance=balance-item.total where owner_id=buyer and balance>=item.total;
  if not found then raise exception using errcode='Z4100'; end if;
  insert into review_local.wallet_entries(order_id,owner_id,kind,amount)
    values(target,buyer,'purchase',item.total) returning * into entry;
  for row_item in select * from public.e3_cart_claims where order_id=target order by product_id loop
    delete from public.cart_items where id=row_item.cart_item_id and quantity=row_item.quantity;
    if not found then
      update public.cart_items set quantity=quantity-row_item.quantity,updated_at=entry.created_at
        where id=row_item.cart_item_id;
    end if;
  end loop;
  update public.e3_cart_claims set resolution='consumed' where order_id=target;
  update public.e3_inventory_reservations set status='consumed',resolved_at=entry.created_at where order_id=target;
  update public.e3_checkout_requests set active_cart_claim=false where order_id=target;
  update public.invoices set status='paid' where order_id=target and invoice_number=item.invoice_number and status='unpaid';
  if not found then raise exception using errcode='Z4100'; end if;
  insert into public.payments(order_id,provider,transaction_id,payment_type,status,paid_at)
    values(target,'ongkirin_balance',entry.id::text,'Saldo Ongkirin','paid',entry.created_at);
  update public.e3_payment_sessions set state='terminal',provider_status='store_credit',
    provider_transaction_id=entry.id::text,updated_at=entry.created_at where order_id=target;
  update public.orders set status='processing',payment_status='paid',updated_at=entry.created_at where id=target;
end $$;
revoke all on function review_local.spend(uuid,uuid,bigint) from public,anon,authenticated,service_role;
commit;
