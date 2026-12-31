-- Socket-only A5 origin. This public landmark is a geographic reference,
-- never a claim that there is a physical outlet. No rates or orders seeded.
-- https://dinaskebudayaan.jakarta.go.id/cagar-budaya/bangunan/monumen-nasional/
-- https://en.wikipedia.org/wiki/National_Monument_(Indonesia) (coordinates)
-- RajaOngkir domestic-destination 10110: GAMBIR, GAMBIR, JAKARTA PUSAT.
begin;
do $$
declare
  depot constant uuid := '00000000-0000-4000-8000-000000017601';
  reference constant text := 'Kawasan Monas, Gambir (titik acuan pengiriman)';
begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null then
    raise exception 'A5 socket required';
  end if;
  insert into public.stores(id,code,name,district,city,province,address_line,
    rajaongkir_location_id,latitude,longitude,packing_weight_grams,is_active,is_demo)
  values(depot,'A5-SANDBOX','Ongkirin Gambir','Gambir','Jakarta Pusat','DKI Jakarta',
    reference,17601,-6.175389,106.827139,10,true,true) on conflict do nothing;
  if not exists(select from public.stores where id=depot and code='A5-SANDBOX'
    and is_active and is_demo and rajaongkir_location_id=17601 and address_line=reference) then
    raise exception 'Unexpected sandbox store';
  end if;
  insert into ongkirin_admin.approved_demo_stores values(depot,reference) on conflict do nothing;
  if not exists(select from ongkirin_admin.approved_demo_stores
    where store_id=depot and approved_address_line=reference) then
    raise exception 'Unapproved sandbox store';
  end if;
  insert into review_local.store_scope(store_id) values(depot) on conflict do nothing;
  perform review_local.register_city(17601,'3173');
end $$;
commit;
