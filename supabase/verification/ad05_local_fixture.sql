-- Disposable PostgreSQL only, after applying repo migrations to a blank DB.
-- Auth users and JWT subjects are synthetic. This does not test Supabase Auth.
\set ON_ERROR_STOP on
begin;
do $$ begin
  if current_database() <> 'ongkirin_ad05_disposable'
    or inet_server_addr() is distinct from '127.0.0.1'::inet then
    raise exception 'AD-05 fixture requires the named disposable loopback database';
  end if;
end $$;

insert into auth.users (id, email, email_confirmed_at) values
  ('00000000-0000-4000-8000-000000000001', 'buyer@example.invalid', now()),
  ('00000000-0000-4000-8000-000000000002', 'operator@example.invalid', now()),
  ('00000000-0000-4000-8000-000000000003', 'unconfirmed@example.invalid', null);
update public.profiles set role = 'admin' where id in (
  '00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000003'
);

insert into public.addresses (id, user_id, recipient_name, phone, address_line, city, province)
values ('00000000-0000-4000-8000-000000000011', '00000000-0000-4000-8000-000000000001',
  'Fixture', '0000000', 'Fixture', 'Fixture', 'Fixture');
insert into public.stores (id, code, name, district, city, province, address_line,
  rajaongkir_location_id, latitude, longitude, packing_weight_grams, is_active)
values ('00000000-0000-4000-8000-000000000021', 'AD05-LOCAL', 'Fixture', 'Fixture', 'Fixture', 'Fixture', 'Fixture',
  1, 0, 0, 10, true);
insert into public.products (id, name, slug, price, stock, category_id, weight_grams, is_demo, is_active)
select '00000000-0000-4000-8000-000000000031', 'Fixture', 'ad05-local', 4500, 4, id, 100, true, true
from public.product_categories order by slug limit 1;
insert into public.products (id, name, slug, price, is_demo, is_active)
values ('00000000-0000-4000-8000-000000000032', 'Inactive fixture', 'ad05-local-inactive', 4500, true, false);

set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000001', true) as test_subject \gset
insert into public.cart_items (user_id, product_id, quantity)
values ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000031', 1);
do $$ begin
  if public.is_admin() or (select count(*) from public.profiles) <> 1
    or (select count(*) from public.addresses) <> 1
    or (select count(*) from public.cart_items) <> 1 then
    raise exception 'Buyer ownership check failed';
  end if;
  begin
    update public.profiles set role = 'admin' where id = auth.uid();
    raise exception 'Consumer profile role write unexpectedly succeeded';
  exception when insufficient_privilege then null;
  end;
  begin
    perform raw_response from public.payments;
    raise exception 'Consumer payment payload read unexpectedly succeeded';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.commit_checkout_v2(null, null, null);
    raise exception 'Consumer reached checkout RPC directly';
  exception when insufficient_privilege then null;
  end;
end $$;

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000002', true) as test_subject \gset
do $$ begin
  if not public.is_admin() or (select count(*) from public.profiles) <> 1
    or exists (select 1 from public.addresses) or exists (select 1 from public.cart_items) then
    raise exception 'Admin crossed consumer ownership boundary';
  end if;
end $$;

select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000003', true) as test_subject \gset
do $$ begin
  if public.is_admin() then raise exception 'Unconfirmed admin unexpectedly authorized'; end if;
end $$;

set local role anon;
select set_config('request.jwt.claim.sub', '', true) as test_subject \gset
do $$ begin
  if auth.uid() is not null or not exists (select 1 from public.products where slug = 'ad05-local')
    or exists (select 1 from public.products where slug = 'ad05-local-inactive') then
    raise exception 'Anonymous catalog visibility failed';
  end if;
  begin
    perform id from public.profiles;
    raise exception 'Anonymous profile read unexpectedly succeeded';
  exception when insufficient_privilege then null;
  end;
end $$;

reset role;
insert into public.e3_checkout_quotes (id, user_id, address_id, store_id, checkout_source, request_hash,
  snapshot, subtotal, shipping_cost, total, expires_at)
select quote.id, cart.user_id, '00000000-0000-4000-8000-000000000011',
  '00000000-0000-4000-8000-000000000021', 'cart', repeat('a', 64), jsonb_build_object(
    'items', jsonb_build_array(jsonb_build_object(
      'product_id', cart.product_id, 'cart_item_id', cart.id, 'checkout_generation', cart.checkout_generation,
      'product_name', 'Fixture', 'unit_weight_grams', 100, 'quantity', 1, 'unit_price', 4500, 'subtotal', 4500
    )),
    'address', jsonb_build_object('recipient_name', 'Fixture', 'phone', '0000000', 'address_line', 'Fixture',
      'city', 'Fixture', 'province', 'Fixture'),
    'store', jsonb_build_object('name', 'Fixture', 'packing_weight_grams', 10),
    'courier', jsonb_build_object('code', 'test', 'name', 'Fixture', 'service', 'Fixture', 'etd', ''),
    'origin_id', 1, 'destination_id', 2, 'product_weight_grams', 100, 'packing_weight_grams', 10
  ), 4500, 5000, 9500, now() + interval '1 hour'
from public.cart_items cart cross join (values
  ('00000000-0000-4000-8000-000000000041'::uuid), ('00000000-0000-4000-8000-000000000042'::uuid)
) as quote(id) where cart.product_id = '00000000-0000-4000-8000-000000000031';

commit;
\echo PASS auth trigger, buyer/admin ownership, role write and RPC denied, payment payload private, anon catalog
