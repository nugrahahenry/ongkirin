-- Synthetic A5 review data. Only executed through the private Compose DB socket.
begin;
select set_config('review.first_buyer', :'buyer', true);
select set_config('review.second_buyer', :'second', true);
do $$
declare
  cohort constant uuid := '00000000-0000-4000-8000-0000000000a5';
  mode text;
  buyer uuid;
  product public.products;
  cart public.cart_items;
  place uuid;
  depot uuid;
  quote uuid;
  target uuid;
  amount bigint;
begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null
     or exists(select from ongkirin_admin.demo_order_cohort) then
    raise exception 'A5 local fixture requires an empty review cohort';
  end if;
  insert into ongkirin_admin.catalog_settings(low_stock_threshold) values(5);
  insert into public.stores(code,name,district,city,province,address_line,
    rajaongkir_location_id,latitude,longitude,packing_weight_grams,is_active,is_demo)
    values ('A5-LOCAL','Gudang Demo Ongkirin','Area uji','Kota simulasi','Wilayah demo',
      'Lokasi simulasi lokal',1,0,0,10,true,true) returning id into depot;
  insert into ongkirin_admin.approved_demo_stores values(depot,'Lokasi simulasi lokal');
  insert into public.products(sku,name,slug,price,stock,category_id,unit_label,weight_grams,is_active,is_demo)
    select 'DEMO-'||k, title, 'demo-'||lower(k), price, qty, c.id, unit, grams, active, true
    from (values
      ('BM','Bubble mailer','kemasan',3500,18,'pcs',25,true),
      ('BW','Bubble wrap','pelindung',4500,5,'rol',100,true),
      ('LK','Lakban bening','perekat',6000,8,'rol',80,true),
      ('PT','Printer Thermal Mini','alat-seller',175000,3,'unit',450,true),
      ('KD','Kardus pengiriman','kemasan',8500,24,'pcs',150,true),
      ('LB','Label pengiriman','label-branding',18000,0,'pak',75,false)
    ) x(k,title,category,price,qty,unit,grams,active)
    join public.product_categories c on c.slug=x.category;
  foreach mode in array array['BM','BW','LK','PT','KD'] loop
    buyer := current_setting(case when mode='KD' then 'review.second_buyer' else 'review.first_buyer' end)::uuid;
    select * into strict product from public.products where sku='DEMO-'||mode;
    insert into public.addresses(user_id,recipient_name,phone,address_line,city,province)
      values(buyer,'Fixture','0000000','Fixture','Fixture','Fixture') returning id into place;
    insert into public.cart_items(user_id,product_id,quantity) values (buyer,product.id,1) returning * into cart;
    amount := product.price+5000;
    insert into public.e3_checkout_quotes(user_id,address_id,store_id,checkout_source,request_hash,
      snapshot,subtotal,shipping_cost,total,expires_at)
    values (buyer,place,depot,'cart',repeat('a',64),jsonb_build_object(
      'items',jsonb_build_array(jsonb_build_object('product_id',product.id,'cart_item_id',cart.id,
        'checkout_generation',cart.checkout_generation,'sku',product.sku,'product_name',product.name,'unit_weight_grams',product.weight_grams,
        'quantity',1,'unit_price',product.price,'subtotal',product.price)),
      'address',jsonb_build_object('recipient_name','Fixture','phone','0000000',
        'address_line','Fixture','city','Fixture','province','Fixture'),
      'store',jsonb_build_object('name','Gudang Demo Ongkirin','packing_weight_grams',10),
      'courier',jsonb_build_object('code','test','name','Simulasi lokal','service','Demo'),
      'origin_id',1,'destination_id',2,'product_weight_grams',product.weight_grams,'packing_weight_grams',10
    ),product.price,5000,amount,now()+interval '10 minutes') returning id into quote;
    target := (public.commit_checkout_v2(buyer,quote,gen_random_uuid())->>'order_id')::uuid;
    if mode in ('BM','BW','LK') then
      if public.apply_verified_payment_v2(target,encode(sha256(convert_to(target::text,'UTF8')),'hex'),
          gen_random_uuid()::text,case when mode='LK' then 'expire' else 'capture' end,
          amount,'accept','IDR','sandbox',mode='LK')->>'result' is distinct from 'applied' then
        raise exception 'Fixture reconciliation failed';
      end if;
    end if;
    if mode='BM' then
      update public.orders set status='completed' where id=target;
    elsif mode='KD' then
      update public.orders set fulfillment_review=true where id=target;
    end if;
    insert into ongkirin_admin.demo_order_cohort values(target,cohort);
  end loop;
end $$;
commit;
