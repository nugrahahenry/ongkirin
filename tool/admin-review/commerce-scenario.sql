-- Isolated seven-day example. Exercise E3 in a subtransaction, without any
-- provider calls. Only the checked, anonymous aggregate leaves the subtransaction.
begin;
set local time zone 'UTC';
do $$
declare
  batch uuid := gen_random_uuid();
  today date := current_date;
  buyer uuid;
  depot public.stores;
  place uuid;
  cart public.cart_items;
  item public.products;
  packaging public.products;
  protection public.products;
  carrier text;
  destination text;
  stamp timestamptz;
  quote uuid;
  target uuid;
  latest uuid;
  first_repeat uuid;
  last_route uuid;
  result jsonb;
  counts bigint[];
  i integer;
  offset_days integer;
begin
  if inet_client_addr() is not null or to_regclass('review_local.operator') is null
    or not exists(select from review_local.scenario_report where singleton)
    then raise exception 'Requires the A5 review runner'; end if;
  counts:=array[(select count(*) from public.orders),(select count(*) from auth.users),
    (select count(*) from review_local.order_evidence)];
  begin
    select * into strict depot from public.stores where code='A5-LOCAL' and is_demo;
    insert into public.products(sku,name,slug,price,stock,category_id,unit_label,weight_grams,is_active,is_demo)
      select 'QA-'||gen_random_uuid(),'Kemasan',gen_random_uuid()::text,3500,150,id,'pcs',25,true,true
      from public.product_categories where slug='kemasan' returning * into strict packaging;
    insert into public.products(sku,name,slug,price,stock,category_id,unit_label,weight_grams,is_active,is_demo)
      select 'QA-'||gen_random_uuid(),'Pelindung',gen_random_uuid()::text,3500,150,id,'pcs',25,true,true
      from public.product_categories where slug='pelindung' returning * into strict protection;
    for i in 1..60 loop
      -- No login, credentials or user metadata. These rows never commit.
      insert into auth.users(id) values(gen_random_uuid()) returning id into buyer;
      insert into public.addresses(user_id,recipient_name,phone,address_line,city,province)
        values(buyer,'Fixture','0000000','Fixture','Fixture','Fixture') returning id into place;
      carrier:=case when i<=21 then 'jne' when i<=37 then 'jnt' when i<=50 then 'sicepat' else 'jne' end;
      destination:=case when i<=37 then '3273' when i<=50 then '3275' else '3578' end;
      -- 40 mature sellers. #41 bought earlier. #42-59 are not sellers.
      -- #60 has not completed 30 days. #1 repeats twice but counts once.
      foreach offset_days in array
        case when i=1 then array[35,6,3] when i<=15 then array[35,6]
             when i<=17 then array[35,5] when i=18 then array[35,6]
             when i<=40 then array[35,2] when i=41 then array[38,35,6] else array[2] end
      loop
        item:=packaging;
        if i=18 and offset_days=6 then item:=protection; end if;
        stamp:=(today-offset_days)::timestamp;
        if i=17 and offset_days=5 then stamp:=stamp+interval '1 second'; end if;
        insert into public.cart_items(user_id,product_id,quantity) values(buyer,item.id,1) returning * into cart;
        insert into public.e3_checkout_quotes(user_id,address_id,store_id,checkout_source,request_hash,
          snapshot,subtotal,shipping_cost,total,expires_at)
        values(buyer,place,depot.id,'cart',repeat('a',64),jsonb_build_object(
          'items',jsonb_build_array(jsonb_build_object('product_id',item.id,'cart_item_id',cart.id,
            'checkout_generation',cart.checkout_generation,'sku',item.sku,'product_name',item.name,
            'unit_weight_grams',25,'quantity',1,'unit_price',3500,'subtotal',3500)),
          'address',jsonb_build_object('recipient_name','Fixture','phone','0000000',
            'address_line','Fixture','city','Fixture','province','Fixture'),
          'store',jsonb_build_object('name',depot.name,'packing_weight_grams',10),
          'courier',jsonb_build_object('code',carrier,'name',carrier,'service','Fixture'),
          'origin_id',1,'destination_id',2,'product_weight_grams',25,'packing_weight_grams',10
        ),3500,5000,8500,now()+interval '10 minutes') returning id into quote;
        target:=(public.commit_checkout_v2(buyer,quote,gen_random_uuid())->>'order_id')::uuid;
        if public.apply_verified_payment_v2(target,encode(sha256(convert_to(target::text,'UTF8')),'hex'),
            gen_random_uuid()::text,'capture',8500,'accept','IDR','sandbox',false)->>'result' is distinct from 'applied'
          then raise exception 'E3 fixture reconciliation failed'; end if;
        update public.orders set created_at=stamp-interval '1 minute' where id=target;
        update public.e3_payment_events set processed_at=stamp where order_id=target;
        insert into ongkirin_admin.demo_order_cohort values(target,batch);
        insert into review_local.order_evidence values(target,'3171',destination,
          i<=41 or i=60,array[item.category_id]);
        if i=1 and offset_days=6 then first_repeat:=target; end if;
        if i=16 and offset_days=5 then latest:=target; end if;
        if i=60 then last_route:=target; end if;
      end loop;
    end loop;

    result:=review_local.commerce_rollup(today-7,today,batch);
    if result is distinct from '{"corridors":[["3171","3273","jne",22],["3171","3273","jnt",16],
      ["3171","3275","sicepat",13],["3171","3578","jne",10]],"retention":[40,16]}'::jsonb then
      raise exception 'Unexpected E3 route or retention totals: %',result;
    end if;
    if review_local.commerce_rollup(today-30,today,batch)->'retention' is distinct from '[41,17]'::jsonb
      or review_local.commerce_rollup(today-90,today,batch)->'retention' is distinct from '[41,17]'::jsonb then
      raise exception 'First purchase must respect cohort boundaries'; end if;
    insert into public.e3_payment_events(order_id,event_hash,provider_transaction_id,observed_status,gross_amount,processed_at,result)
      select order_id,encode(sha256(convert_to(gen_random_uuid()::text,'UTF8')),'hex'),
        provider_transaction_id,observed_status,gross_amount,processed_at,e.result
      from public.e3_payment_events e where e.order_id=first_repeat and e.result='applied';
    if not found or review_local.commerce_rollup(today-7,today,batch) is distinct from result then
      raise exception 'Payment replay duplicated an order'; end if;
    update public.orders set fulfillment_review=true where id=latest;
    if review_local.commerce_rollup(today-7,today,batch)->'retention' is distinct from '[40,15]'::jsonb then
      raise exception 'Review orders must not count'; end if;
    update public.orders set courier_code='pos' where id=first_repeat;
    if review_local.commerce_rollup(today-7,today,batch)->'corridors' is distinct from 'null'::jsonb then
      raise exception 'Mismatched quote leaked'; end if;
    update public.orders set courier_code='jne' where id=first_repeat;
    update review_local.order_evidence set origin_city=null,destination_city=null where order_id=first_repeat;
    if review_local.commerce_rollup(today-7,today,batch)->'corridors' is distinct from 'null'::jsonb then
      raise exception 'Partial geography leaked'; end if;
    update review_local.order_evidence set origin_city='3171',destination_city='3273',
      restock_categories=null where order_id=first_repeat;
    if review_local.commerce_rollup(today-7,today,batch)->'retention' is distinct from 'null'::jsonb then
      raise exception 'Missing categories leaked'; end if;
    update review_local.order_evidence set seller_at_purchase=null where order_id=first_repeat;
    update public.orders set fulfillment_review=true where id=last_route;
    if review_local.commerce_rollup(today-7,today,batch) is distinct from '{"corridors":null,"retention":null}'::jsonb then
      raise exception 'Small route or incomplete seller evidence leaked'; end if;
    raise sqlstate 'ZQ002' using message='Discard E3 example';
  exception when sqlstate 'ZQ002' then null;
  end;
  if result is null or counts<>array[(select count(*) from public.orders),(select count(*) from auth.users),
    (select count(*) from review_local.order_evidence)] or exists(
      select from ongkirin_admin.demo_order_cohort where fixture_run=batch)
    then raise exception 'Incomplete commerce rollback'; end if;
  update review_local.scenario_report set summary=summary||result where singleton;
end $$;
commit;
