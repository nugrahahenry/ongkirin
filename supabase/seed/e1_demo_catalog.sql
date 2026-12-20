-- OPT-IN demo data, not a schema migration. Run only in verified dev/staging.
-- Existing mapped SKUs are retained; conflicting legacy name/slug aborts, not overwritten.
begin;
lock table public.products in share row exclusive mode;
lock table public.bundle_items in share row exclusive mode;
create temporary table e1_catalog_seed (
 sku text primary key,name text,slug text,category_slug text,price bigint,weight_grams integer,
 unit_label text,stock integer,length_cm numeric,width_cm numeric,height_cm numeric,is_bundle boolean
) on commit drop;
insert into e1_catalog_seed values
 ('PKG-001', 'Kardus S', 'kardus-s', 'kemasan', 3500, 150, '1 pcs', 40, 25, 20, 15, false),
 ('PKG-002', 'Kardus M', 'kardus-m', 'kemasan', 6000, 250, '1 pcs', 30, 35, 25, 20, false),
 ('PKG-003', 'Kardus L', 'kardus-l', 'kemasan', 10000, 450, '1 pcs', 20, 50, 35, 30, false),
 ('PKG-004', 'Lakban bening', 'lakban-bening', 'perekat', 8500, 180, '1 roll', 35, null, null, null, false),
 ('PKG-005', 'Lakban cokelat', 'lakban-cokelat', 'perekat', 8500, 180, '1 roll', 35, null, null, null, false),
 ('PKG-006', 'Bubble wrap', 'bubble-wrap', 'pelindung', 4500, 80, '1 meter', 50, null, null, null, false),
 ('PKG-007', 'Polymailer hitam', 'polymailer-hitam', 'kemasan', 1500, 20, '1 pcs', 100, null, null, null, false),
 ('PKG-008', 'Bubble mailer', 'bubble-mailer', 'kemasan', 3500, 35, '1 pcs', 60, null, null, null, false),
 ('PKG-009', 'Stiker fragile', 'stiker-fragile', 'label-branding', 5000, 30, '1 pack', 25, null, null, null, false),
 ('PKG-010', 'Cutter packing', 'cutter-packing', 'alat-seller', 9500, 60, '1 pcs', 15, null, null, null, false),
 ('PKG-011', 'Stretch film', 'stretch-film', 'perekat', 24000, 500, '1 roll', 12, null, null, null, false),
 ('PKG-012', 'Honeycomb wrap', 'honeycomb-wrap', 'pelindung', 18000, 220, '1 roll', 10, null, null, null, false),
 ('PKG-013', 'Pastel Polymailer Set', 'pastel-polymailer-set', 'kemasan', 18000, 200, '10 pcs', 30, null, null, null, false),
 ('PKG-014', 'Protective Foam Sheet', 'protective-foam-sheet', 'pelindung', 12000, 120, '1 pack', 25, null, null, null, false),
 ('PKG-015', 'Kertas cacah kraft', 'kertas-cacah-kraft', 'pelindung', 8000, 100, '1 pack', 35, null, null, null, false),
 ('PKG-016', 'Kraft Paper Tape', 'kraft-paper-tape', 'perekat', 15000, 160, '1 roll', 30, null, null, null, false),
 ('PKG-017', 'Easy Tape Dispenser', 'easy-tape-dispenser', 'alat-seller', 28000, 350, '1 pcs', 15, null, null, null, false),
 ('PKG-018', 'Timbangan Paket Digital', 'timbangan-paket-digital', 'alat-seller', 89000, 650, '1 unit', 10, null, null, null, false),
 ('PKG-019', 'Printer Thermal Mini', 'printer-thermal-mini', 'alat-seller', 349000, 1100, '1 unit', 8, null, null, null, false),
 ('PKG-020', 'Thank You Card Set', 'thank-you-card-set', 'label-branding', 15000, 100, '20 pcs', 35, null, null, null, false),
 ('PKG-021', 'Thermal Shipping Label', 'thermal-shipping-label', 'label-branding', 25000, 250, '1 roll', 30, null, null, null, false),
 ('PKG-022', 'Sealing Sticker Set', 'sealing-sticker-set', 'label-branding', 10000, 40, '1 pack', 40, null, null, null, false),
 ('PKG-023', 'Premium Gift Box', 'premium-gift-box', 'gift-hampers', 35000, 300, '1 pcs', 20, 25, 25, 12, false),
 ('PKG-024', 'Satin Ribbon Set', 'satin-ribbon-set', 'gift-hampers', 9000, 50, '1 set', 30, null, null, null, false),
 ('PKG-025', 'Pastel Tissue Paper', 'pastel-tissue-paper', 'gift-hampers', 8000, 80, '1 pack', 35, null, null, null, false),
 ('PKG-026', 'Premium Paper Bag', 'premium-paper-bag', 'gift-hampers', 12000, 100, '1 pcs', 25, null, null, null, false),
 ('PKG-027', 'Greeting Card Set', 'greeting-card-set', 'gift-hampers', 5000, 25, '1 set', 40, null, null, null, false),
 ('PKG-028', 'Seller Starter Kit', 'seller-starter-kit', 'paket-bundling', 99000, 2560, '1 kit', 10, null, null, null, true),
 ('PKG-029', 'Safe Shipping Kit', 'safe-shipping-kit', 'paket-bundling', 49000, 1170, '1 kit', 15, null, null, null, true),
 ('PKG-030', 'Special Gift Kit', 'special-gift-kit', 'paket-bundling', 59000, 555, '1 kit', 15, null, null, null, true);
create temporary table e1_bundle_seed (parent_sku text,component_sku text,quantity integer,primary key(parent_sku,component_sku)) on commit drop;
insert into e1_bundle_seed values
 ('PKG-028','PKG-001',10),
 ('PKG-028','PKG-007',10),
 ('PKG-028','PKG-004',2),
 ('PKG-028','PKG-006',5),
 ('PKG-028','PKG-020',1),
 ('PKG-029','PKG-002',2),
 ('PKG-029','PKG-006',3),
 ('PKG-029','PKG-012',1),
 ('PKG-029','PKG-009',1),
 ('PKG-029','PKG-004',1),
 ('PKG-030','PKG-023',1),
 ('PKG-030','PKG-024',1),
 ('PKG-030','PKG-025',1),
 ('PKG-030','PKG-027',1),
 ('PKG-030','PKG-015',1);
do $$ begin
 if exists (select 1 from e1_catalog_seed s join public.products p
   on (lower(trim(p.name))=lower(trim(s.name)) or lower(p.slug)=lower(s.slug))
   where p.sku is distinct from s.sku) then
   raise exception 'Legacy name/slug conflict: explicitly map existing product IDs to SKUs before seed';
 end if;
 if exists (select 1 from e1_catalog_seed s join public.products p on p.sku=s.sku
   where p.name is distinct from s.name or not p.is_demo or p.is_bundle is distinct from s.is_bundle
      or p.weight_grams is distinct from s.weight_grams or p.unit_label is distinct from s.unit_label
      or p.category_id is distinct from (select c.id from public.product_categories c where c.slug=s.category_slug)) then
   raise exception 'Existing SKU metadata differs: review explicit reconciliation; no automatic overwrite';
 end if;
 if exists (select 1 from e1_catalog_seed s where not exists (select 1 from public.product_categories c where c.slug=s.category_slug)) then
   raise exception 'Missing category';
 end if;
end $$;
insert into public.products(sku,name,slug,description,category_id,price,weight_grams,unit_label,stock,length_cm,width_cm,height_cm,is_bundle,is_demo,is_active)
select s.sku,s.name,s.slug,'',c.id,s.price,s.weight_grams,s.unit_label,s.stock,s.length_cm,s.width_cm,s.height_cm,s.is_bundle,true,true
from e1_catalog_seed s join public.product_categories c on c.slug=s.category_slug
on conflict (sku) do nothing;
-- Never overwrite stock, price, photos, descriptions, or existing order/product IDs on reruns.
do $$ begin
 if exists (select 1 from public.bundle_items bi join public.products b on b.id=bi.bundle_product_id
   join public.products c on c.id=bi.component_product_id
   where b.sku in (select parent_sku from e1_bundle_seed) and not exists
    (select 1 from e1_bundle_seed s where s.parent_sku=b.sku and s.component_sku=c.sku and s.quantity=bi.quantity)) then
  raise exception 'Existing bundle composition differs from approved seed';
 end if;
end $$;
insert into public.bundle_items(bundle_product_id,component_product_id,quantity)
select b.id,c.id,s.quantity from e1_bundle_seed s join public.products b on b.sku=s.parent_sku join public.products c on c.sku=s.component_sku
on conflict (bundle_product_id,component_product_id) do nothing;
commit;
