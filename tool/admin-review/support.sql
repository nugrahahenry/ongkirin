-- Socket-only A5 after-sales register. No transfer, provider request or payment mutation.
begin;
do $$ begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null then
    raise exception 'A5 socket required';
  end if;
end $$;

create table if not exists review_local.support_operators (
  operator_id uuid primary key references review_local.operator(id) on delete cascade
);
create table if not exists review_local.support_events (
  order_id uuid not null references public.orders(id),
  revision integer not null check(revision>0),
  actor uuid not null,
  action text not null check(action in (
    'missing_package','damaged','wrong_item','incomplete',
    'check_delivery','check_contents','accept_solution','reopen',
    'approve_refund')),
  total bigint not null check(total>0),
  event_time timestamptz not null default clock_timestamp(),
  primary key(order_id,revision)
);
alter table review_local.support_operators enable row level security;
alter table review_local.support_events enable row level security;
revoke all on review_local.support_events, review_local.support_operators
  from public,anon,authenticated,service_role;

-- The original cancellation is the first event, including cancellations
-- that predate this register. Never copy an order or adjust inventory again.
create or replace view review_local.case_history with (security_invoker=true) as
select c.order_id,1 as revision,'cancel_refund'::text as action,c.decided_at as event_time
  from review_local.cancellations c where c.refund_required
union all
select order_id,revision,action,event_time from review_local.support_events;
create or replace view review_local.case_heads with (security_invoker=true) as
select distinct on (order_id) order_id,revision,action,event_time,
  case when action='accept_solution' then 'closed'
       when action in ('cancel_refund','approve_refund') then 'refunds'
       else 'complaints' end as bucket
  from review_local.case_history order by order_id,revision desc;
revoke all on review_local.case_history,review_local.case_heads from public,anon,authenticated,service_role;

create or replace function review_local.support_snapshot(target uuid)
returns jsonb language sql stable security invoker set search_path='' as $$
  select jsonb_build_object( 'total',o.total,'credited_at',(select created_at from review_local.wallet_entries where order_id=target and kind='refund'),
    'reason',(select reason from review_local.evidence where order_id=target and purpose=
      case when o.status in ('shipped','completed') then 'complaint' else 'cancel' end),'history',coalesce((
    select jsonb_agg(jsonb_build_object('revision',h.revision,'action',h.action,'at',h.event_time)
                     order by h.revision)
    from review_local.case_history h where h.order_id=o.id
  ),'[]'::jsonb)) from public.orders o where o.id=target
$$;
revoke all on function review_local.support_snapshot(uuid) from public,anon,authenticated,service_role;

create or replace function review_local.support_request(
  p_user_id uuid,p_session_id uuid,p_operation text,p_order_id uuid,p_action text,p_revision integer
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
  staff boolean:=p_operation in ('ADM-SUPPORT','ADM-CASES');
  denial text;
  snapshot jsonb;
  body jsonb;
  head review_local.case_heads;
  conflict constant jsonb:='{"outcome":"fulfillment_conflict"}';
  invalid constant jsonb:='{"outcome":"invalid_request"}';
  amount bigint;
  current_status text;
begin
  if p_operation is null or p_action is null or (not staff and p_operation<>'SHOP-SUPPORT') then return invalid; end if;
  denial:=review_local.fulfillment_auth(p_user_id,p_session_id,staff);
  if denial is not null then return jsonb_build_object('outcome',denial); end if;
  if staff then
    perform 1 from review_local.support_operators where operator_id=p_user_id for share;
    if not found then return '{"outcome":"forbidden"}'; end if;
  end if;
  if p_operation='ADM-CASES' then
    if p_action not in ('complaints','refunds','closed') or p_revision is not null then return invalid; end if;
    perform 1 from ongkirin_admin.operator_capabilities
      where operator_id=p_user_id and operation='ADM-ORDER-L' for share;
    if not found then return '{"outcome":"forbidden"}'; end if;
    -- Page on the stable first event, not a mutable latest timestamp.
    with visible as materialized (
      select h.order_id,u.invoice_number,h.action,h.event_time,first_event.event_time as started
      from review_local.case_heads h
      join review_local.case_history first_event on first_event.order_id=h.order_id and first_event.revision=1
      join review_local.order_updates u on u.order_id=h.order_id and u.kind='processing' and u.user_id<>p_user_id
      where h.bucket=p_action
      union all
      select c.order_id,u.invoice_number,'requested',c.requested_at,c.requested_at
      from review_local.cancellations c join review_local.order_updates u
        on u.order_id=c.order_id and u.kind='requested' and u.user_id<>p_user_id
      where p_action='complaints' and c.outcome='requested'
    ), page as (
      select * from visible where p_order_id is null or (started,order_id)<
        (select started,order_id from visible where order_id=p_order_id)
      order by started desc,order_id desc limit 21
    )
    select case when p_order_id is not null and not exists(select from visible where order_id=p_order_id)
      then null else jsonb_build_object('items',coalesce((select jsonb_agg(jsonb_build_object(
        'order_id',x.order_id,'invoice_number',x.invoice_number,'action',x.action,'at',x.event_time)
        order by x.started desc,x.order_id desc) from (select * from page order by started desc,order_id desc limit 20) x),
        '[]'::jsonb),'has_more',(select count(*)>20 from page)) end into body;
    if body is null then return '{"outcome":"not_found"}'; end if;
  else
    if p_order_id is null or p_revision is null or p_revision<0 then return invalid; end if;
    -- Share the order lock and all payment, ownership, reservation and cohort
    -- checks with dispatch. Never take an amount, buyer or final status from the client.
    snapshot:=review_local.dispatch_request(p_user_id,p_session_id,
      case when staff then 'ADM-FULFILLMENT' else 'SHOP-FULFILLMENT' end,p_order_id,null);
    if snapshot->>'outcome' is distinct from 'ready' then return snapshot; end if;
    current_status:=snapshot#>>'{data,status}';
    if current_status not in ('shipped','completed') and
      (snapshot#>>'{data,cancellation}') is distinct from 'restocked' then return conflict; end if;
    select o.total into amount from public.orders o join public.invoices i
      on i.order_id=o.id and i.invoice_number=o.invoice_number and i.status='paid'
      where o.id=p_order_id and o.payment_status='paid';
    if amount is null or exists(select from review_local.support_events where order_id=p_order_id and total<>amount)
      then return conflict; end if;
    select * into head from review_local.case_heads where order_id=p_order_id;
    if coalesce(head.revision,0)<>p_revision then
      if not exists(select from review_local.support_events where order_id=p_order_id
         and revision=head.revision and revision-1=p_revision and action=p_action and actor=p_user_id)
        then return conflict; end if;
    else
      if not coalesce(case
        when not staff and head.order_id is null then
          current_status in ('shipped','completed') and exists(select from review_local.evidence where order_id=p_order_id
            and purpose='complaint' and reason=p_action) and (p_action in ('damaged','wrong_item','incomplete')
            or (p_action='missing_package' and current_status='shipped'))
        when staff and head.action in ('damaged','wrong_item','incomplete','missing_package','reopen') then
          p_action in ('check_delivery','check_contents','approve_refund')
        when not staff and head.action in ('check_delivery','check_contents') then
          p_action in ('accept_solution','reopen')
        else false end,false) then return conflict; end if;
      insert into review_local.support_events(order_id,revision,actor,action,total)
        values(p_order_id,p_revision+1,p_user_id,p_action,amount);
      if p_action='approve_refund' then perform review_local.credit_order(p_order_id,'complaint'); end if;
    end if;
    body:=jsonb_build_object('order_id',p_order_id,'support',review_local.support_snapshot(p_order_id));
  end if;
  return jsonb_build_object('outcome','ready','as_of',clock_timestamp(),'data',body);
exception when sqlstate 'Z4100' or unique_violation then return conflict;
end $$;
create or replace function public.review_support_v1(
  p_user_id uuid,p_session_id uuid,p_operation text,p_order_id uuid,p_action text,p_revision integer
) returns jsonb language sql security invoker set search_path='' as $$
 select review_local.support_request(p_user_id,p_session_id,p_operation,p_order_id,p_action,p_revision)
$$;
revoke all on function review_local.support_request(uuid,uuid,text,uuid,text,integer),
  public.review_support_v1(uuid,uuid,text,uuid,text,integer) from public,anon,authenticated;
grant execute on function review_local.support_request(uuid,uuid,text,uuid,text,integer),
  public.review_support_v1(uuid,uuid,text,uuid,text,integer) to service_role;
commit;
