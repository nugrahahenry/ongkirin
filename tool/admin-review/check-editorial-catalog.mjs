// Explicit local integration check. Both runs stay in one rolled-back transaction.
import {sql} from "../admin-local-stack.mjs";
import {editorialSeedBody} from "./editorial-catalog.mjs";

const run=editorialSeedBody();
const result=sql(`
begin;
lock table public.products in share row exclusive mode;
create temporary table previous_products on commit drop as select * from public.products;
${run}
do $check$
begin
  if exists (table previous_products except table public.products) then
    raise exception 'Existing products were changed';
  end if;
  if (select count(*) from e1_catalog_seed s join public.products p using(sku) where p.is_demo) <> 30
    or exists (table e1_bundle_seed except
      select b.sku,c.sku,bi.quantity from public.bundle_items bi
      join public.products b on b.id=bi.bundle_product_id
      join public.products c on c.id=bi.component_product_id) then
    raise exception 'Missing products or bundle components';
  end if;
end $check$;
create temporary table populated on commit drop as select * from public.products;
create temporary table composed on commit drop as select * from public.bundle_items;
drop table pg_temp.e1_catalog_seed, pg_temp.e1_bundle_seed;
${run}
do $check$
begin
  if exists (table populated except table public.products)
    or exists (table public.products except table populated)
    or exists (table composed except table public.bundle_items)
    or exists (table public.bundle_items except table composed) then
    raise exception 'Unexpected changes on restart';
  end if;
end $check$;
select count(*), (select count(*) from e1_bundle_seed) from e1_catalog_seed;
rollback;
`,"Uji katalog editorial lokal");
console.log("PASS local catalog replay (products|components): "+result);
