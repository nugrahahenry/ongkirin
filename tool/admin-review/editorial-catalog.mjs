import {readFileSync} from "node:fs";

// Only the local A5 runner uses this adapter. Keep the canonical products,
// bundle quantities and the E1 conflict checks in a single source of truth.
export function editorialSeedBody() {
  const source=readFileSync(new URL("../../supabase/seed/e1_demo_catalog.sql",import.meta.url),"utf8")
    .replaceAll("\r","").trim();
  const checks=source.indexOf("\ndo $$ begin");
  if(checks<0 || !source.includes("begin;\nlock table public.products") ||
      !source.slice(0,checks).includes("insert into e1_bundle_seed") ||
      !source.slice(checks).includes("insert into public.products(") ||
      !source.endsWith("\ncommit;")) throw new Error("Struktur seed E1 berubah. Tinjau ulang katalog lokal.");

  return source.slice(source.indexOf("begin;\nlock table public.products")+"begin;".length,checks)+`
do $local$
declare existing integer;
begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null
    or not exists (select from ongkirin_admin.demo_order_cohort
      where fixture_run='00000000-0000-4000-8000-0000000000a5') then
    raise exception 'Local A5 fixtures required';
  end if;
  select count(*) into existing from public.products p join e1_catalog_seed s using(sku);
  if existing not in (0, (select count(*) from e1_catalog_seed))
    or exists (select from public.products p join e1_catalog_seed s using(sku)
      where p.is_demo is not true or p.is_bundle is distinct from s.is_bundle) then
    raise exception 'Incomplete or conflicting local editorial catalog';
  end if;
end $local$;

-- A5 already has four different variants with these names. Only adjust
-- incoming labels, never reassign a SKU referenced by an order or hold.
update e1_catalog_seed set name = name || ' (' ||
  case when sku='PKG-006' then unit_label else weight_grams || ' g' end || ')'
  where sku in ('PKG-004','PKG-006','PKG-008','PKG-019');

-- Check under E1's locks. Preserve all subsequent admin edits on restart.
select not exists (select from public.products join e1_catalog_seed using(sku)) as install_catalog \\gset
\\if :install_catalog
`+source.slice(checks,-"commit;".length)+`\\endif
`;
}

export function buildEditorialSeed() {
  return "begin;\n"+editorialSeedBody()+"commit;\n";
}
