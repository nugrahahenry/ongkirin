-- Ongkirin Data API grants
-- Run this after 20261219000100_ongkirin_ecommerce.sql.

grant usage on schema public to anon, authenticated, service_role;

grant select on public.products to anon, authenticated;
grant select, update on public.profiles to authenticated;
grant select, insert, update, delete on public.addresses to authenticated;
grant select, insert, update, delete on public.cart_items to authenticated;
grant select on public.orders to authenticated;
grant select on public.order_items to authenticated;
grant select on public.shipping_quotes to authenticated;
grant select on public.payments to authenticated;
grant select on public.invoices to authenticated;

grant all privileges on all tables in schema public to service_role;
grant all privileges on all sequences in schema public to service_role;
