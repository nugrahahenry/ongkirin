-- Local QA only. Exercise checkout in a subtransaction and keep just two
-- aggregate arrays. Never insert synthetic payments into the live report.
begin;
do $$
declare
  buyer uuid;
  sid uuid;
  product public.products;
  depot uuid;
  depot_name text;
  cart public.cart_items;
  place uuid;
  amount bigint;
  quote uuid;
  target uuid;
  report jsonb;
  today date := (statement_timestamp() at time zone 'UTC')::date;
  old_count bigint;
  old_visits bigint;
  i int;
begin
  if inet_client_addr() is not null or to_regclass('review_local.operator') is null then
    raise exception 'Requires A5 socket';
  end if;
  select id into strict buyer from review_local.operator;
  if exists(select from public.cart_items where user_id=buyer) then
    raise exception 'Scenario requires an empty A5 operator cart';
  end if;
  select count(*) into old_count from public.orders;
  select count(*) into old_visits from review_local.visits;
  begin
    -- This subtransaction is ALWAYS rolled back. Isolate existing visits.
    delete from review_local.visit_keys where day=today;
    delete from review_local.visits where day=today;
    select id,name into strict depot,depot_name from public.stores where code='A5-LOCAL' and is_demo;
    insert into public.products(sku,name,slug,price,stock,category_id,unit_label,weight_grams,is_active,is_demo)
      select 'QA-'||gen_random_uuid(),'Kemasan',gen_random_uuid()::text,3500,100,id,'pcs',25,true,true
      from public.product_categories where slug='kemasan' returning * into strict product;
    insert into public.addresses(user_id,recipient_name,phone,address_line,city,province)
      values(buyer,'Fixture','0000000','Fixture','Fixture','Fixture') returning id into place;
    for i in 1..60 loop
      sid := gen_random_uuid();
      perform review_local.observe(buyer,sid,'DETAIL',product.id,null);
      perform review_local.observe(buyer,sid,'CATALOG',null,null);
      perform review_local.observe(buyer,sid,'CATALOG',null,null);
      if i<=38 then
        perform review_local.observe(buyer,sid,'COLLECTION',null,'seller-essentials');
        perform review_local.observe(buyer,sid,'COLLECTION',null,'seller-essentials');
      end if;
      if i<=17 then perform review_local.observe(buyer,sid,'COLLECTION',null,'koleksi-hadiah'); end if;
      if i<=25 then perform review_local.observe(buyer,sid,'COLLECTION',null,'bundling-pilihan'); end if;
      if i<=12 then perform review_local.observe(buyer,sid,'COLLECTION',null,'saatnya-restock'); end if;
      if i>41 then continue; end if;
      perform review_local.observe(buyer,sid,'DETAIL',product.id,null);
      perform review_local.observe(buyer,sid,'CART',product.id,null); -- no cart yet
      if i>25 then continue; end if;
      insert into public.cart_items(user_id,product_id,quantity) values(buyer,product.id,1) returning * into cart;
      perform review_local.observe(buyer,sid,'CART',product.id,null);
      perform review_local.observe(buyer,sid,'CART',product.id,null);
      if i>12 then
        delete from public.cart_items where id=cart.id;
        continue;
      end if;
      amount := product.price+5000;
          insert into public.e3_checkout_quotes(user_id,address_id,store_id,checkout_source,request_hash,
            snapshot,subtotal,shipping_cost,total,expires_at)
          values (buyer,place,depot,'cart',repeat('a',64),jsonb_build_object(
            'items',jsonb_build_array(jsonb_build_object('product_id',product.id,'cart_item_id',cart.id,
              'checkout_generation',cart.checkout_generation,'sku',product.sku,'product_name',product.name,'unit_weight_grams',product.weight_grams,
              'quantity',1,'unit_price',product.price,'subtotal',product.price)),
            'address',jsonb_build_object('recipient_name','Fixture','phone','0000000',
              'address_line','Fixture','city','Fixture','province','Fixture'),
            'store',jsonb_build_object('name',depot_name,'packing_weight_grams',10),
            'courier',jsonb_build_object('code','test','name','Simulasi lokal','service','Demo'),
            'origin_id',1,'destination_id',2,'product_weight_grams',product.weight_grams,'packing_weight_grams',10
          ),product.price,5000,amount,now()+interval '10 minutes') returning id into quote;
          target := (public.commit_checkout_v2(buyer,quote,gen_random_uuid())->>'order_id')::uuid;
      if public.apply_verified_payment_v2(target,encode(sha256(convert_to(target::text,'UTF8')),'hex'),
          gen_random_uuid()::text,'capture',amount,'accept','IDR','sandbox',false)->>'result' is distinct from 'applied'
        then raise exception 'Scenario reconciliation failed'; end if;
      if not exists(select from ongkirin_admin.demo_order_cohort where order_id=target)
        then raise exception 'A5 checkout was not enrolled'; end if;
    end loop;
    report := review_local.rollup(today,today+1);
    if report is distinct from '{"funnel":[60,41,25,12],"collections":[38,17,25,12]}'::jsonb then
      raise exception 'Incorrect journey or click counts: %',report;
    end if;
    update public.orders set fulfillment_review=true where user_id=buyer and id in
      (select order_id from public.e3_cart_claims where product_id=product.id limit 3);
    if (review_local.rollup(today,today+1)->'funnel') is distinct from 'null'::jsonb then
      raise exception 'Review or small groups must not qualify';
    end if;
    raise sqlstate 'ZQ001' using message='Undo isolated exercise';
  exception when sqlstate 'ZQ001' then null;
  end;
  if report is null or old_count<>(select count(*) from public.orders)
    or old_visits<>(select count(*) from review_local.visits)
    or exists(select from public.products where id=product.id) then
    raise exception 'Incomplete rollback';
  end if;
  insert into review_local.scenario_report(summary) values(report)
    on conflict(singleton) do update set summary=excluded.summary;
end $$;
commit;
