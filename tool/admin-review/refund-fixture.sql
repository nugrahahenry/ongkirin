-- Only the disposable refund stack creates this sentinel. No enrolled orders,
-- no live inventory or user data. Both purchases use actual E3 checkout.
begin;
do $$ begin
  if inet_client_addr() is not null or to_regclass('review_local.refund_test') is null or
    exists(select from public.orders) or exists(select from review_local.wallet_accounts) then
    raise exception 'An empty disposable refund database is required';
  end if;
end $$;
insert into review_local.operator values(:'staff');
update public.profiles set role='admin' where id=:'staff';
insert into ongkirin_admin.operator_capabilities(operator_id,operation)
  values(:'staff','ADM-ORDER-L'),(:'staff','ADM-ORDER-D');
insert into review_local.shipping_operators values(:'staff');
insert into review_local.support_operators values(:'staff');
insert into public.stores(code,name,district,city,province,address_line,
  rajaongkir_location_id,latitude,longitude,packing_weight_grams,is_active,is_demo)
  values ('A5-REFUND','Fixture','Fixture','Fixture','Fixture','Fixture',1,0,0,10,true,true);
insert into ongkirin_admin.approved_demo_stores
  select id,address_line from public.stores where code='A5-REFUND';
insert into review_local.store_scope(store_id) select id from public.stores where code='A5-REFUND';
insert into public.products(sku,name,slug,price,stock,category_id,unit_label,weight_grams,is_active,is_demo)
  select 'REFUND-'||x.code,x.title,'refund-'||lower(x.code),x.price,5,c.id,'pcs',25,true,true
    from (values ('BW','Bubble wrap',4500,'pelindung'),('BM','Bubble mailer',3500,'kemasan')) x(code,title,price,slug)
    join public.product_categories c on c.slug=x.slug;
insert into public.addresses(user_id,recipient_name,phone,address_line,city,province,rajaongkir_location_id)
  values(:'buyer','Fixture','0000000','Fixture','Fixture','Fixture',2);
-- Fixture opening funds, never a fake payment confirmation or Midtrans event.
insert into review_local.wallet_accounts(owner_id,balance) values(:'buyer',9500);

create function review_local.fixture_checkout(buyer uuid, product_code text) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare
  product public.products;
  cart public.cart_items;
  depot uuid;
  place uuid;
  quote uuid;
begin
  select * into strict product from public.products where sku=product_code and is_demo;
  select id into strict depot from public.stores where code='A5-REFUND';
  select id into strict place from public.addresses where user_id=buyer;
  insert into public.cart_items(user_id,product_id,quantity) values(buyer,product.id,1) returning * into cart;
  insert into public.e3_checkout_quotes(user_id,address_id,store_id,checkout_source,request_hash,
    snapshot,subtotal,shipping_cost,total,expires_at)
  values(buyer,place,depot,'cart',repeat('a',64),jsonb_build_object(
    'items',jsonb_build_array(jsonb_build_object('product_id',product.id,'cart_item_id',cart.id,
      'checkout_generation',cart.checkout_generation,'sku',product.sku,'product_name',product.name,
      'unit_weight_grams',product.weight_grams,'quantity',1,'unit_price',product.price,'subtotal',product.price)),
    'address',jsonb_build_object('recipient_name','Fixture','phone','0000000',
      'address_line','Fixture','city','Fixture','province','Fixture'),
    'store',jsonb_build_object('name','Fixture','packing_weight_grams',10),
    'courier',jsonb_build_object('code','test','name','Fixture','service','Fixture'),
    'origin_id',1,'destination_id',2,'product_weight_grams',product.weight_grams,'packing_weight_grams',10
  ),product.price,5000,product.price+5000,now()+interval '15 minutes') returning id into quote;
  return public.commit_checkout_v2(buyer,quote,gen_random_uuid());
end $$;
revoke all on function review_local.fixture_checkout(uuid,text) from public,anon,authenticated,service_role;
commit;
