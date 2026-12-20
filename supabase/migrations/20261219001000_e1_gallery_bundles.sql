create table public.product_images (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  image_url text not null check (length(trim(image_url)) > 0),
  alt_text text not null default '',
  sort_order integer not null default 0 check (sort_order >= 0),
  unique(product_id,sort_order)
);
create table public.bundle_items (
  bundle_product_id uuid not null references public.products(id) on delete restrict,
  component_product_id uuid not null references public.products(id) on delete restrict,
  quantity integer not null check (quantity > 0),
  primary key(bundle_product_id,component_product_id),
  check (bundle_product_id <> component_product_id)
);
-- Keep bundles one-level only. Stock remains independent, not derived from component stock.
create index bundle_items_component_idx on public.bundle_items(component_product_id);
create function public.e1_validate_bundle_item() returns trigger language plpgsql
set search_path = '' as $$
begin
  if not exists (select 1 from public.products where id=new.bundle_product_id and is_bundle) or
     not exists (select 1 from public.products where id=new.component_product_id and not is_bundle) then
    raise exception 'Bundle parent must be a bundle and component must be a non-bundle product';
  end if;
  return new;
end; $$;
create trigger e1_bundle_item_validate before insert or update on public.bundle_items
for each row execute function public.e1_validate_bundle_item();
create function public.e1_guard_bundle_kind() returns trigger language plpgsql set search_path='' as $$
begin
  if new.is_bundle is distinct from old.is_bundle and exists (
    select 1 from public.bundle_items where bundle_product_id=old.id or component_product_id=old.id
  ) then raise exception 'Remove bundle relationships before changing product kind'; end if;
  return new;
end; $$;
create trigger e1_product_bundle_kind before update of is_bundle on public.products
for each row execute function public.e1_guard_bundle_kind();
-- Authoring bundle relationships is server-only. Serialize concurrent catalog edits in the authoring service.
alter table public.product_images enable row level security;
alter table public.bundle_items enable row level security;
revoke all on public.product_images,public.bundle_items from public,anon,authenticated;
grant select on public.product_images,public.bundle_items to anon,authenticated;
grant all on public.product_images,public.bundle_items to service_role;
create policy e1_gallery_read on public.product_images for select to anon,authenticated
using (exists (select 1 from public.products p where p.id=product_id and p.is_active));
create policy e1_bundle_read on public.bundle_items for select to anon,authenticated
using (exists (select 1 from public.products p where p.id=bundle_product_id and p.is_active and p.is_bundle)
 and exists (select 1 from public.products p where p.id=component_product_id and p.is_active and not p.is_bundle));
