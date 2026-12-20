-- Additive fields only: no change to the existing checkout Edge Function in E1.
alter table public.orders
 add column store_id uuid references public.stores(id) on delete restrict,
 add column store_name_snapshot text,
 add column product_weight_grams integer check (product_weight_grams > 0),
 add column packing_weight_grams integer check (packing_weight_grams >= 0),
 add constraint orders_e1_weight_context check (
  (product_weight_grams is null and packing_weight_grams is null) or
  (product_weight_grams is not null and packing_weight_grams is not null and
   weight_grams::bigint = product_weight_grams::bigint + packing_weight_grams::bigint)
 );
alter table public.order_items
 add column sku_snapshot text,
 add column unit_weight_grams integer check (unit_weight_grams > 0),
 add column unit_label_snapshot text;
create index orders_store_idx on public.orders(store_id);
-- E3 will populate these fields and require server-validated data on new checkout contracts.
