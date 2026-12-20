create table public.stores (
 id uuid primary key default gen_random_uuid(),
 code text not null unique check (length(trim(code)) > 0),
 name text not null check (length(trim(name)) > 0),
 district text not null,
 city text not null,
 province text not null,
 address_line text,
 rajaongkir_location_id integer check (rajaongkir_location_id > 0),
 latitude numeric(9,6) check (latitude between -90 and 90),
 longitude numeric(9,6) check (longitude between -180 and 180),
 packing_weight_grams integer not null default 100 check (packing_weight_grams >= 0),
 is_demo boolean not null default true,
 is_active boolean not null default false,
 check ((latitude is null) = (longitude is null)),
 check (not is_active or (rajaongkir_location_id is not null and latitude is not null and longitude is not null
    and address_line is not null and length(trim(address_line)) > 0))
);
alter table public.stores enable row level security;
revoke all on public.stores from public,anon,authenticated;
grant select on public.stores to anon,authenticated;
grant all on public.stores to service_role;
create policy e1_stores_read on public.stores for select to anon,authenticated using (is_active);
-- Deliberately inactive: no invented street address, coordinates or RajaOngkir IDs.
insert into public.stores(code,name,district,city,province) values
 ('ONG-NORTH','Ongkirin Jakarta Utara','Kelapa Gading','Jakarta Utara','DKI Jakarta'),
 ('ONG-CENTRAL','Ongkirin Jakarta Pusat','Kemayoran','Jakarta Pusat','DKI Jakarta'),
 ('ONG-WEST','Ongkirin Jakarta Barat','Grogol','Jakarta Barat','DKI Jakarta');
