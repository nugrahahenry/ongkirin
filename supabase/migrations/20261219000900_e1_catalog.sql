-- E1 candidate. Apply only after reconciling migrations 001–008.
create table public.product_categories (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (length(trim(slug)) > 0),
  name text not null unique check (length(trim(name)) > 0),
  sort_order integer not null default 0 check (sort_order >= 0),
  is_active boolean not null default true
);
alter table public.products
  add column sku text unique check (sku is null or length(trim(sku)) > 0),
  add column category_id uuid references public.product_categories(id) on delete restrict,
  add column weight_grams integer check (weight_grams > 0),
  add column unit_label text check (unit_label is null or length(trim(unit_label)) > 0),
  add column length_cm numeric(10,2) check (length_cm > 0),
  add column width_cm numeric(10,2) check (width_cm > 0),
  add column height_cm numeric(10,2) check (height_cm > 0),
  add column is_bundle boolean not null default false,
  add column is_demo boolean not null default false;
-- Legacy rows remain readable; E3 must reject missing trusted weight/category as appropriate.
create index products_category_active_idx on public.products(category_id,is_active);
alter table public.product_categories enable row level security;
revoke all on public.product_categories from public,anon,authenticated;
grant select on public.product_categories to anon,authenticated;
grant all on public.product_categories to service_role;
create policy e1_categories_active_read on public.product_categories for select to anon,authenticated using (is_active);
insert into public.product_categories(slug,name,sort_order) values
 ('kemasan','Kemasan',1),('pelindung','Pelindung',2),('perekat','Perekat',3),
 ('alat-seller','Alat Seller',4),('label-branding','Label & Branding',5),
 ('gift-hampers','Gift & Hampers',6),('paket-bundling','Paket Bundling',7);
