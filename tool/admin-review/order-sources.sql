-- Private A5 sources, installed only on the review stack. No new client RPCs.
begin;
do $$ begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null then
    raise exception 'A5 socket required';
  end if;
end $$;

-- A store requires both A1 approval and separate analytics enrollment. The
-- bootstrap orders (test courier, unverified geography) are a different run.
create table if not exists review_local.store_scope (
  store_id uuid primary key references ongkirin_admin.approved_demo_stores(store_id),
  batch uuid unique not null default gen_random_uuid()
);
create table if not exists review_local.city_reference (
  location_id integer primary key check(location_id>0),
  city_code text not null check(city_code ~ '^[0-9]{4}$'),
  disputed boolean not null default false
);
-- Decisions are an append-only timeline, with no change to Auth or profile roles.
create table if not exists review_local.seller_decisions (
  account uuid not null references public.profiles(id) on delete cascade,
  effective_at timestamptz not null check(isfinite(effective_at)),
  seller boolean not null,
  primary key(account,effective_at)
);
create table if not exists review_local.category_rules (
  category_id uuid primary key references public.product_categories(id),
  restock boolean not null
);
alter table review_local.store_scope enable row level security;
alter table review_local.city_reference enable row level security;
alter table review_local.seller_decisions enable row level security;
alter table review_local.category_rules enable row level security;
revoke all on review_local.store_scope,review_local.city_reference,review_local.seller_decisions,
  review_local.category_rules from public,anon,authenticated,service_role;

-- Local restock definition. Unknown categories never silently become non-restock.
insert into review_local.category_rules(category_id,restock)
select id,slug in ('kemasan','pelindung','perekat','label-branding')
from public.product_categories
where slug in ('kemasan','pelindung','perekat','label-branding','alat-seller','gift-hampers','paket-bundling')
on conflict do nothing;

create or replace function review_local.seller_at(buyer uuid, at_time timestamptz)
returns boolean language sql stable security invoker set search_path='' as $$
  select d.seller from review_local.seller_decisions d
  where d.account=buyer and d.effective_at<=at_time order by d.effective_at desc limit 1
$$;

-- A given provider location must never silently move from one city to another.
create or replace function review_local.register_city(provider_id integer,bps text)
returns void language sql security invoker set search_path='' as $$
  insert into review_local.city_reference as known(location_id,city_code)
    values(provider_id,bps)
  on conflict(location_id) do update set disputed=true
    where known.city_code<>excluded.city_code and not known.disputed
$$;

do $$ begin
  if exists(
    select from pg_class c cross join unnest(array['anon','authenticated','service_role']) r
    where c.relnamespace='review_local'::regnamespace
      and c.relname in ('store_scope','city_reference','seller_decisions','category_rules')
      and (not c.relrowsecurity or exists(select from pg_policy where polrelid=c.oid)
        or has_table_privilege(r,c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
        or has_any_column_privilege(r,c.oid,'SELECT,INSERT,UPDATE,REFERENCES'))
  ) then raise exception 'A5 source tables must remain private'; end if;
end $$;
revoke all on function review_local.seller_at(uuid,timestamptz),review_local.register_city(integer,text)
  from public,anon,authenticated,service_role;
commit;
