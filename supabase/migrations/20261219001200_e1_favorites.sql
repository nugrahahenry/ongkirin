create table public.favorites (
 user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
 product_id uuid not null references public.products(id) on delete cascade,
 created_at timestamptz not null default now(),
 primary key(user_id,product_id)
);
create index favorites_product_idx on public.favorites(product_id);
alter table public.favorites enable row level security;
revoke all on public.favorites from public,anon,authenticated;
grant select,insert,delete on public.favorites to authenticated;
grant all on public.favorites to service_role;
create policy e1_favorites_select on public.favorites for select to authenticated using (user_id=(select auth.uid()));
create policy e1_favorites_insert on public.favorites for insert to authenticated
with check (user_id=(select auth.uid()) and exists (select 1 from public.products p where p.id=product_id and p.is_active));
create policy e1_favorites_delete on public.favorites for delete to authenticated using (user_id=(select auth.uid()));
