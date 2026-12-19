-- Minimal Supabase Data API grants.
-- Run this after the Ongkirin tables have been created.

grant usage on schema public to anon;
grant usage on schema public to authenticated;

grant select on table public.products to anon;
grant select on table public.products to authenticated;

grant select, update on table public.profiles to authenticated;
grant select, insert, update, delete on table public.addresses to authenticated;
grant select, insert, update, delete on table public.cart_items to authenticated;
grant select on table public.orders to authenticated;
grant select on table public.order_items to authenticated;
grant select on table public.shipping_quotes to authenticated;
grant select on table public.payments to authenticated;
grant select on table public.invoices to authenticated;

notify pgrst, 'reload schema';
