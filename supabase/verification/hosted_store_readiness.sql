-- Read-only diagnostics. No identifiers, product details, addresses or user records.
select jsonb_build_object(
  'active_demo_store_configured',exists(
    select from public.stores
    where is_demo and is_active and rajaongkir_location_id>0
      and packing_weight_grams>=0 and nullif(btrim(address_line),'') is not null
  ),
  'purchasable_demo_sku',exists(
    select from public.products p
    join public.product_categories c on c.id=p.category_id and c.is_active
    where p.is_demo and p.is_active and not p.is_bundle and p.stock>p.reserved_stock
      and p.reserved_stock>=0 and p.price>0 and p.weight_grams>0
  ),
  'demo_inventory_consistent',not exists(
    select from public.products p where p.is_demo and (
      p.stock<p.reserved_stock or p.reserved_stock<0 or p.reserved_stock is distinct from
        (select coalesce(sum(r.quantity),0) from public.e3_inventory_reservations r
          where r.product_id=p.id and r.status='held'))
  ),
  'other_store_or_product_active',exists(select from public.stores where is_active and is_demo is not true)
    or exists(select from public.products where is_active and is_demo is not true),
  'service_quote_reads',bool_and(has_table_privilege('service_role',t,'SELECT')),
  'cart_grants',has_table_privilege('service_role','public.cart_items','INSERT')
    and has_table_privilege('service_role','public.cart_items','UPDATE')
    and has_table_privilege('service_role','public.cart_items','DELETE'),
  'missing_consumer_columns',coalesce((select jsonb_agg(name order by name) from
    unnest(array['id','status','payment_status','store_id','checkout_version','fulfillment_review']) name
    where not exists(select from pg_attribute where attrelid='public.orders'::regclass
      and attname=name and not attisdropped and has_column_privilege('authenticated',attrelid,attnum,'select'))),'[]')
) as hosted_inventory
from unnest(array['public.addresses','public.products','public.stores','public.cart_items',
  'public.e3_checkout_quotes']) t;
