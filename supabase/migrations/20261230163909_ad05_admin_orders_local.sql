-- A4. No implicit cohort, capability assignment, consumer grants or payment actions.
alter table ongkirin_admin.operator_capabilities
  drop constraint operator_capabilities_operation_check,
  add constraint operator_capabilities_operation_check check (operation in (
    'ADM-CAP', 'ADM-STORES', 'ADM-PROFILE', 'ADM-METRICS-P', 'ADM-CATALOG-L',
    'ADM-STOCK', 'ADM-CREATE', 'ADM-EDIT', 'ADM-ACTIVE',
    'ADM-METRICS-O', 'ADM-ORDER-L', 'ADM-ORDER-D'
  ));

-- Only a disposable test fixture owner can register a synthetic checkout.
-- A store, payment environment or mutable product flag never implies membership.
create table ongkirin_admin.demo_order_cohort (
  order_id uuid primary key references public.e3_checkout_requests(order_id) on delete restrict,
  fixture_run uuid not null
);
alter table ongkirin_admin.demo_order_cohort enable row level security;
revoke all on ongkirin_admin.demo_order_cohort from public, anon, authenticated, service_role;

create function ongkirin_admin.read_orders_v1(
  p_user_id uuid, p_session_id uuid, p_operation text, p_id uuid,
  p_status_group text, p_limit integer, p_after_created_at timestamptz, p_after_id uuid
) returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  result jsonb;
  invalid constant jsonb := '{"outcome":"invalid_request"}';
begin
  if not exists (
    select 1 from auth.sessions s join auth.users u on u.id=s.user_id
    where s.id=p_session_id and s.user_id=p_user_id
      and (s.not_after is null or s.not_after > statement_timestamp())
      and (u.banned_until is null or u.banned_until <= statement_timestamp())
  ) then return jsonb_build_object('outcome','auth_required'); end if;
  if p_operation is null or p_operation not in ('ADM-METRICS-O','ADM-ORDER-L','ADM-ORDER-D')
     or not exists (
       select 1 from public.profiles p join auth.users u on u.id=p.id
       join ongkirin_admin.operator_capabilities c on c.operator_id=p.id
       where p.id=p_user_id and p.role='admin' and u.email_confirmed_at is not null
         and c.operation=p_operation
     ) then return jsonb_build_object('outcome','forbidden'); end if;
  if (p_operation='ADM-ORDER-D') <> (p_id is not null)
     or (p_after_created_at is null) <> (p_after_id is null)
     or (p_operation='ADM-ORDER-L' and (p_limit is null or p_limit not between 1 and 50))
     or (p_operation<>'ADM-ORDER-L' and (p_limit is not null or p_after_id is not null or p_status_group is not null))
     or p_status_group not in ('pending','processing','completed','cancelled','review')
  then return invalid; end if;

  -- One snapshot for each response. The session has one current row per order.
  -- Never select a transaction by event time alone: a denied attempt can rotate.
  with evidence as (
    select o.id, o.invoice_number, o.created_at, o.status, o.payment_status, o.fulfillment_review,
      o.subtotal, o.shipping_cost, o.total, o.courier_name, o.courier_service, o.courier_etd,
      s.state, s.provider_status, s.provider_expires_at,
      s.merchant_order_id=o.invoice_number and s.state<>'unknown'
        and o.total=o.subtotal+o.shipping_cost and o.total between 1 and 9007199254740991 as valid_context,
      pay.status as ledger,
      s.state='ready' and s.generation>0 and s.provider_expires_at>statement_timestamp()
        and s.provider_status in ('deny','failure','cancel','pending') as resumable,
      s.state='terminal' and s.provider_transaction_id is not null
        and pay.transaction_id=s.provider_transaction_id and exists (
          select 1 from public.e3_payment_events e
          where e.order_id=o.id and e.provider_transaction_id=s.provider_transaction_id
            and e.observed_status=s.provider_status and e.gross_amount=o.total
            and e.result='applied' and e.processed_at is not null
        ) as terminal_verified
    from ongkirin_admin.demo_order_cohort cohort
    join public.e3_checkout_requests req on req.order_id=cohort.order_id
    join public.orders o on o.id=req.order_id and o.user_id=req.user_id and o.checkout_version=2
    left join public.e3_payment_sessions s on s.order_id=o.id
    left join public.payments pay on pay.order_id=o.id and pay.provider='midtrans'
    where (p_id is null or o.id=p_id)
      and (p_after_id is null or (o.created_at,o.id)<(p_after_created_at,p_after_id))
  ), classified as (
    select e.*, case
      when fulfillment_review or valid_context is not true or payment_status='refunded' then 'review'
      when payment_status='paid' and terminal_verified and ledger='paid'
        and provider_status in ('settlement','capture') then
        case when status in ('pending','paid','processing') then 'paid'
             when status in ('shipped','completed') then status else 'review' end
      when status='cancelled' and terminal_verified and payment_status='expired'
        and ledger='expired' and provider_status='expire' then 'expired'
      when status='cancelled' and terminal_verified and payment_status in ('failed','pending')
        and ledger='cancelled' and provider_status='cancel' then 'cancelled'
      when status='pending' and state in ('not_started','creating','ready')
        and (ledger is null or ledger in ('pending','failed'))
        and (provider_status is null or provider_status in ('pending','deny','cancel','failure'))
        then case when payment_status='pending' then 'pending'
                  when payment_status='failed' and resumable then 'attemptFailed'
                  else 'review' end
      else 'review' end as kind
    from evidence e
  ), grouped as (
    select c.*, case when kind in ('pending','attemptFailed') then 'pending'
      when kind in ('paid','shipped') then 'processing'
      when kind in ('expired','cancelled') then 'cancelled' else kind end as grp
    from classified c
  ), page as (
    select * from grouped where (p_status_group is null or grp=p_status_group)
    order by created_at desc, id desc limit coalesce(p_limit,1)+1
  ), rows_out as (
    select id, created_at, jsonb_build_object(
      'id',id,'invoice_number',invoice_number,'status',status,'payment_status',payment_status,
      'fulfillment_review',fulfillment_review,'total',total,'courier_name',courier_name,
      'courier_service',courier_service,'checkout_version',2,
      'created_at',to_char(created_at at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),
      'status_kind',kind,'status_group',grp
    ) || case when p_operation='ADM-ORDER-D' then jsonb_build_object(
      'subtotal',subtotal,'shipping_cost',shipping_cost,'courier_etd',courier_etd,
      'payment_expires_at',case when valid_context and state='ready' then
        to_char(provider_expires_at at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"') end
    ) else '{}'::jsonb end as dto
    from page order by created_at desc,id desc limit coalesce(p_limit,1)
  )
  select case p_operation
    when 'ADM-METRICS-O' then (select jsonb_build_object(
      'pending_payment',case when bool_or(status='pending' and payment_status in ('pending','failed')
          and not fulfillment_review and kind='review')
        then jsonb_build_object('status','unavailable','value',null)
        else jsonb_build_object('status','ready','value',count(*) filter (where grp='pending')) end,
      'fulfillment_review',jsonb_build_object('status','ready','value',count(*) filter (where fulfillment_review))
    ) from grouped)
    when 'ADM-ORDER-D' then (select dto from rows_out)
    else jsonb_build_object(
      'items',coalesce((select jsonb_agg(dto order by created_at desc,id desc) from rows_out),'[]'::jsonb),
      'has_more',(select count(*)>p_limit from page)
    ) end into result;
  if result is null then return jsonb_build_object('outcome','not_found'); end if;
  return jsonb_build_object('outcome','ready','data',result,
    'as_of',to_char(statement_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'));
end;
$$;

create function public.admin_orders_read_v1(
  p_user_id uuid, p_session_id uuid, p_operation text, p_id uuid,
  p_status_group text, p_limit integer, p_after_created_at timestamptz, p_after_id uuid
) returns jsonb language sql stable security invoker set search_path = ''
as $$
 select ongkirin_admin.read_orders_v1(p_user_id,p_session_id,p_operation,p_id,
   p_status_group,p_limit,p_after_created_at,p_after_id);
$$;

revoke all on function public.admin_orders_read_v1(uuid,uuid,text,uuid,text,integer,timestamptz,uuid),
  ongkirin_admin.read_orders_v1(uuid,uuid,text,uuid,text,integer,timestamptz,uuid)
  from public, anon, authenticated, service_role;
grant execute on function public.admin_orders_read_v1(uuid,uuid,text,uuid,text,integer,timestamptz,uuid),
  ongkirin_admin.read_orders_v1(uuid,uuid,text,uuid,text,integer,timestamptz,uuid)
  to service_role;
