-- A5 inbox is a projection, not a second mutable copy of the order.
begin;
do $$ begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null then
    raise exception 'A5 socket required';
  end if;
end $$;

create table if not exists review_local.order_reads (
  reader uuid not null references auth.users(id) on delete cascade,
  order_id uuid not null references public.orders(id),
  kind text not null check(kind in ('processing','shipped','waybill','completed')),
  read_at timestamptz not null default clock_timestamp(),
  primary key(reader,order_id,kind)
);
alter table review_local.order_reads enable row level security;
alter table review_local.order_reads drop constraint if exists order_reads_kind_check,
  add constraint order_reads_kind_check check(kind in
    ('processing','shipped','waybill','completed','requested','declined','cancelled'));
revoke all on review_local.order_reads from public,anon,authenticated,service_role;

-- Only events backed by the current successful payment and an enrolled
-- checkout are visible. Do not include a name, address, tracking number or payment ID.
create or replace view review_local.order_updates with (security_invoker=true) as
select o.id as order_id,o.user_id,o.invoice_number,n.kind,n.at_time
from public.orders o
join ongkirin_admin.demo_order_cohort c on c.order_id=o.id
join review_local.store_scope sc on sc.store_id=o.store_id and sc.batch=c.fixture_run
join public.stores st on st.id=o.store_id and st.is_demo
join review_local.order_evidence a on a.order_id=o.id
join public.e3_checkout_requests q on q.order_id=o.id and q.user_id=o.user_id
  and q.checkout_source='cart' and not q.active_cart_claim
join public.e3_payment_sessions s on s.order_id=o.id and s.merchant_order_id=o.invoice_number
  and s.state='terminal' and s.provider_status in ('capture','settlement')
join public.payments p on p.order_id=o.id and p.provider='midtrans' and p.status='paid'
  and p.transaction_id=s.provider_transaction_id
cross join lateral (
  select min(e.processed_at) paid_at, bool_or(e.observed_status=s.provider_status) verified
  from public.e3_payment_events e where e.order_id=o.id and e.result='applied'
    and e.gross_amount=o.total and e.provider_transaction_id=s.provider_transaction_id
    and e.observed_status in ('capture','settlement') and e.processed_at is not null
) ev
left join review_local.fulfillment_events sent on sent.order_id=o.id and sent.action='ship'
left join review_local.fulfillment_events got on got.order_id=o.id and got.action='receive' and got.actor=o.user_id
left join review_local.waybills w on w.order_id=o.id and not w.at_dispatch
left join review_local.cancellations d on d.order_id=o.id
cross join lateral (values ('processing',ev.paid_at),('shipped',sent.occurred_at),
  ('waybill',w.recorded_at),('completed',got.occurred_at),('requested',d.requested_at),
  ('declined',case when d.outcome='declined' then d.decided_at end),
  ('cancelled',case when d.outcome='restocked' then d.decided_at end)) n(kind,at_time)
where o.checkout_version=2 and o.payment_status='paid' and not o.fulfillment_review
  and o.total>0 and o.total=o.subtotal+o.shipping_cost and ev.verified and ev.paid_at>=o.created_at
  and n.at_time is not null
  and ((o.status='processing' and sent.order_id is null and got.order_id is null)
    or (o.status='cancelled' and d.outcome='restocked' and o.local_cancelled_at=d.decided_at
        and sent.order_id is null and got.order_id is null)
    or (o.status='shipped' and sent.occurred_at>=ev.paid_at and got.order_id is null)
    or (o.status='completed' and got.occurred_at>=sent.occurred_at and sent.occurred_at>=ev.paid_at))
union all
select o.id,o.user_id,o.invoice_number,'cancelled',d.decided_at
from public.orders o
join review_local.cancellations d on d.order_id=o.id and d.outcome='released' and d.decided_at=o.local_cancelled_at
join ongkirin_admin.demo_order_cohort c on c.order_id=o.id
join review_local.store_scope sc on sc.store_id=o.store_id and sc.batch=c.fixture_run
join public.stores st on st.id=o.store_id and st.is_demo
join review_local.order_evidence a on a.order_id=o.id
join public.e3_checkout_requests r on r.order_id=o.id and r.user_id=o.user_id and not r.active_cart_claim
join public.e3_payment_sessions s on s.order_id=o.id and s.merchant_order_id=o.invoice_number
where o.checkout_version=2 and not o.fulfillment_review and o.status='cancelled' and o.payment_status='pending'
  and s.state='terminal' and s.generation=0 and s.provider_status is null;
revoke all on review_local.order_updates from public,anon,authenticated,service_role;

create or replace function review_local.inbox_request(
  p_user_id uuid,p_session_id uuid,p_operation text,p_order_id uuid,p_kind text,p_unread boolean
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
  staff boolean:=p_operation in ('ADM-INBOX','ADM-READ');
  marking boolean:=p_operation in ('ADM-READ','SHOP-READ');
  denial text;
  anchor timestamptz;
  payload jsonb;
begin
  if p_operation is null or (not staff and p_operation not in ('SHOP-INBOX','SHOP-READ'))
    or (p_order_id is null)<>(p_kind is null) or p_kind not in
      ('processing','shipped','waybill','completed','requested','declined','cancelled')
    or (marking and (p_order_id is null or p_unread is not null))
    or (not marking and p_unread is null)
    then return '{"outcome":"invalid_request"}'; end if;
  denial:=review_local.fulfillment_auth(p_user_id,p_session_id,staff);
  if denial is not null then return jsonb_build_object('outcome',denial); end if;

  if p_order_id is not null then
    select at_time into anchor from review_local.order_updates u
      where u.order_id=p_order_id and u.kind=p_kind and (u.user_id<>p_user_id)=staff;
    if not found then return '{"outcome":"not_found"}'; end if;
  end if;
  if marking then
    insert into review_local.order_reads(reader,order_id,kind)
      values(p_user_id,p_order_id,p_kind) on conflict do nothing;
    payload:='{"marked":true}';
  else
    with visible as materialized (
      select u.*,r.read_at is null as unread from review_local.order_updates u
      left join review_local.order_reads r on r.reader=p_user_id and r.order_id=u.order_id and r.kind=u.kind
      where (u.user_id<>p_user_id)=staff
    ), page as (
      select at_time,order_id,kind,invoice_number,unread from visible
      where (not p_unread or unread) and (anchor is null or (at_time,order_id,kind)<(anchor,p_order_id,p_kind))
      order by at_time desc,order_id desc,kind desc limit 21
    )
    select jsonb_build_object(
      'unread_count',(select count(*) from visible where unread),
      'has_more',(select count(*)>20 from page),
      'items',coalesce((select jsonb_agg(to_jsonb(x) order by at_time desc,order_id desc,kind desc)
        from (select * from page order by at_time desc,order_id desc,kind desc limit 20) x),'[]'::jsonb))
      into payload;
  end if;
  return jsonb_build_object('outcome','ready','as_of',clock_timestamp(),'data',payload);
end $$;
create or replace function public.review_inbox_v1(
  p_user_id uuid,p_session_id uuid,p_operation text,p_order_id uuid,p_kind text,p_unread boolean
) returns jsonb language sql security invoker set search_path='' as $$
  select review_local.inbox_request(p_user_id,p_session_id,p_operation,p_order_id,p_kind,p_unread)
$$;
revoke all on function review_local.inbox_request(uuid,uuid,text,uuid,text,boolean),
  public.review_inbox_v1(uuid,uuid,text,uuid,text,boolean) from public,anon,authenticated;
grant execute on function review_local.inbox_request(uuid,uuid,text,uuid,text,boolean),
  public.review_inbox_v1(uuid,uuid,text,uuid,text,boolean) to service_role;
commit;
