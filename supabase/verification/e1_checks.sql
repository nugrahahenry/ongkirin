-- Read-only operator checks AFTER E1 + approved demo seed in dev/staging.
-- Expected seed values only on a clean demo; existing inventory can differ legitimately.
select count(*) as category_count from public.product_categories; -- 7
select count(*) as seeded_sku_count, sum(stock) as current_stock_units,
 count(*) filter(where weight_grams is null or unit_label is null) as incomplete
from public.products where sku ~ '^PKG-(00[1-9]|01[0-9]|02[0-9]|030)$' and is_demo; -- 30,880,0 initially
select c.name,count(p.id) as sku_count from public.product_categories c
left join public.products p on p.category_id=c.id and p.is_demo and p.sku ~ '^PKG-(00[1-9]|01[0-9]|02[0-9]|030)$' group by c.id,c.name order by c.name;
select b.sku,b.weight_grams as bundle_weight,sum(c.weight_grams::bigint * bi.quantity) as calculated_contents_weight,
 b.weight_grams = sum(c.weight_grams::bigint * bi.quantity) as matches
from public.bundle_items bi join public.products b on b.id=bi.bundle_product_id join public.products c on c.id=bi.component_product_id
where b.sku in ('PKG-028','PKG-029','PKG-030') group by b.id,b.sku,b.weight_grams order by b.sku;
with cart(sku,quantity) as (values ('PKG-028',1),('PKG-002',2),('PKG-004',1))
select count(*) as matched_lines,sum(cart.quantity) as units,sum(p.price*cart.quantity) as subtotal,
 sum(p.weight_grams::bigint*cart.quantity) as contents_grams,
 sum(p.weight_grams::bigint*cart.quantity)+100 as demo_shipping_grams
from cart join public.products p using(sku); -- 3,4,119500,3240,3340 initially
select code,is_active,rajaongkir_location_id is not null as has_location_id, latitude is not null and longitude is not null as has_coordinates
from public.stores order by code; -- three inactive until verified
select count(*) as legacy_products_needing_review from public.products where sku is null or weight_grams is null;
select c.relname,c.relrowsecurity from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relname in ('product_categories','product_images','bundle_items','stores','favorites');
select table_name,grantee,privilege_type from information_schema.role_table_grants where table_schema='public' and table_name in ('product_categories','product_images','bundle_items','stores','favorites') and grantee in ('anon','authenticated','service_role') order by table_name,grantee,privilege_type;
select tablename,policyname,roles,cmd,qual,with_check from pg_policies where schemaname='public' and tablename in ('product_categories','product_images','bundle_items','stores','favorites') order by tablename,policyname;
