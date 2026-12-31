-- A5 only. The seller timeline is separate from Auth roles and is never backdated.
begin;
do $$ begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null then
    raise exception 'A5 socket required';
  end if;
end $$;

create table if not exists review_local.operator (id uuid primary key references auth.users(id));
create table if not exists review_local.seller_reviewers (
  operator_id uuid primary key references review_local.operator(id) on delete cascade
);
create table if not exists review_local.seller_applications (
  id uuid primary key default gen_random_uuid(),
  account uuid not null references public.profiles(id) on delete cascade,
  business text not null check (business in ('own_brand','reseller','handmade')),
  volume text not null check (volume in ('small','medium','large')),
  submitted_at timestamptz not null default clock_timestamp(),
  state text not null default 'pending' check (state in ('pending','approved','rejected')),
  reason text check (reason in ('data_mismatch','not_eligible')),
  reviewed_at timestamptz,
  reviewer uuid,
  check (reviewer is distinct from account),
  check ((state='pending')=(reviewed_at is null) and (reviewed_at is null)=(reviewer is null)),
  check ((state='rejected')=(reason is not null))
);
create unique index if not exists seller_one_pending on review_local.seller_applications(account) where state='pending';
create index if not exists seller_latest on review_local.seller_applications(account,submitted_at desc,id desc);
create index if not exists seller_inbox on review_local.seller_applications(submitted_at,id) where state='pending';
alter table review_local.seller_applications enable row level security;
alter table review_local.seller_reviewers enable row level security;
revoke all on review_local.seller_applications,review_local.seller_reviewers from public,anon,authenticated,service_role;

create or replace function review_local.seller_request(
  p_user_id uuid,p_session_id uuid,p_operation text,p_application uuid,
  p_business text,p_volume text,p_confirmed boolean,p_decision text,p_reason text
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
  item review_local.seller_applications%rowtype;
  payload jsonb;
  decided timestamptz;
  active boolean;
  inbox jsonb;
begin
  perform 1 from auth.sessions s join auth.users u on s.user_id=u.id
    where s.id=p_session_id and s.user_id=p_user_id and u.email_confirmed_at is not null
      and (s.not_after is null or s.not_after>now()) and (u.banned_until is null or u.banned_until<=now())
    for share of s,u;
  if not found then return '{"outcome":"auth_required"}'; end if;
  if p_operation in ('STATUS','APPLY') then
    -- One account lock also serializes simultaneous first submissions.
    perform 1 from public.profiles where id=p_user_id and role='user' for update;
    if not found then return '{"outcome":"forbidden"}'; end if;
    if p_decision is not null or p_reason is not null or
      (case when p_operation='STATUS' then p_application is null and p_business is null
         and p_volume is null and p_confirmed is null
       else p_confirmed and p_business in ('own_brand','reseller','handmade')
         and p_volume in ('small','medium','large') end) is not true
    then return '{"outcome":"invalid_request"}'; end if;
    select * into item from review_local.seller_applications where account=p_user_id
      order by submitted_at desc,id desc limit 1;
    active := review_local.seller_at(p_user_id,clock_timestamp()) is true;
    if p_operation='APPLY' then
      if active or (item.state='pending' and (item.business<>p_business or item.volume<>p_volume))
        then return '{"outcome":"seller_conflict"}'; end if;
      if item.state is distinct from 'pending' then
        -- Resubmission must explicitly acknowledge the latest closed application.
        if p_application is distinct from item.id then return '{"outcome":"seller_conflict"}'; end if;
        insert into review_local.seller_applications(account,business,volume)
          values(p_user_id,p_business,p_volume) returning * into item;
      end if;
    end if;
    payload := jsonb_build_object('state',case when active then 'active'
        when item.state='approved' then 'inactive' else coalesce(item.state,'none') end,
      'application_id',item.id,'reason',case when not active then item.reason end);
  elsif p_operation in ('QUEUE','REVIEW') then
    perform 1 from public.profiles p join review_local.seller_reviewers r on r.operator_id=p.id
      where p.id=p_user_id and p.role='admin' for share of p,r;
    if not found then return '{"outcome":"forbidden"}'; end if;
    if p_business is not null or p_volume is not null then return '{"outcome":"invalid_request"}'; end if;
    if p_operation='QUEUE' then
      if p_application is not null or p_confirmed is not null or p_decision is not null or p_reason is not null
        then return '{"outcome":"invalid_request"}'; end if;
      select coalesce(jsonb_agg(row_data order by submitted_at,id),'[]'::jsonb) into inbox from (
        select a.submitted_at,a.id,jsonb_build_object('application_id',a.id,'business',a.business,
          'volume',a.volume,'submitted_at',a.submitted_at) row_data
        from review_local.seller_applications a
        where a.state='pending' and a.account<>p_user_id
        order by a.submitted_at,a.id limit 26
      ) q;
      payload := jsonb_build_object('items',inbox-25,'has_more',jsonb_array_length(inbox)>25);
    else
      if p_application is null or p_confirmed is not true or
        ((p_decision='approved' and p_reason is null) or
         (p_decision='rejected' and p_reason in ('data_mismatch','not_eligible'))) is not true
        then return '{"outcome":"invalid_request"}'; end if;
      select * into item from review_local.seller_applications
        where id=p_application and account<>p_user_id for update;
      if not found then return '{"outcome":"not_found"}'; end if;
      if item.state='pending' then
        perform 1 from public.profiles p join auth.users u on u.id=p.id
          where p.id=item.account and p.role='user' and u.email_confirmed_at is not null
            and (u.banned_until is null or u.banned_until<=now()) for share of p,u;
        if not found then return '{"outcome":"seller_conflict"}'; end if;
        decided := clock_timestamp();
        if p_decision='approved' then
          if review_local.seller_at(item.account,decided) is true
            then return '{"outcome":"seller_conflict"}'; end if;
          insert into review_local.seller_decisions(account,effective_at,seller)
            values(item.account,decided,true);
        end if;
        update review_local.seller_applications set state=p_decision,reason=p_reason,
          reviewer=p_user_id,reviewed_at=decided where id=item.id;
      elsif item.state<>p_decision or item.reason is distinct from p_reason or item.reviewer<>p_user_id then
        return '{"outcome":"seller_conflict"}';
      end if;
      payload := jsonb_build_object('application_id',item.id,'decision',p_decision);
    end if;
  else return '{"outcome":"invalid_request"}';
  end if;
  return jsonb_build_object('outcome','ready','as_of',clock_timestamp(),'data',payload);
end $$;

create or replace function public.review_seller_v1(
  p_user_id uuid,p_session_id uuid,p_operation text,p_application uuid,
  p_business text,p_volume text,p_confirmed boolean,p_decision text,p_reason text
) returns jsonb language sql security invoker set search_path='' as $$
  select review_local.seller_request(p_user_id,p_session_id,p_operation,p_application,
    p_business,p_volume,p_confirmed,p_decision,p_reason)
$$;
revoke all on function review_local.seller_request(uuid,uuid,text,uuid,text,text,boolean,text,text),
  public.review_seller_v1(uuid,uuid,text,uuid,text,text,boolean,text,text) from public,anon,authenticated;
grant execute on function review_local.seller_request(uuid,uuid,text,uuid,text,text,boolean,text,text),
  public.review_seller_v1(uuid,uuid,text,uuid,text,text,boolean,text,text) to service_role;
do $$ begin
  if exists(select from pg_class c cross join unnest(array['anon','authenticated','service_role']) r
    where c.relnamespace='review_local'::regnamespace and c.relname in ('seller_reviewers','seller_applications')
      and (not c.relrowsecurity or exists(select from pg_policy where polrelid=c.oid)
        or has_table_privilege(r,c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
        or has_any_column_privilege(r,c.oid,'SELECT,INSERT,UPDATE,REFERENCES')))
    or exists(select from pg_proc p where p.oid='public.review_seller_v1(uuid,uuid,text,uuid,text,text,boolean,text,text)'::regprocedure
      and (p.prosecdef or has_function_privilege('anon',p.oid,'EXECUTE')
        or has_function_privilege('authenticated',p.oid,'EXECUTE')
        or not has_function_privilege('service_role',p.oid,'EXECUTE')))
    then raise exception 'Unsafe seller permissions'; end if;
end $$;
commit;
