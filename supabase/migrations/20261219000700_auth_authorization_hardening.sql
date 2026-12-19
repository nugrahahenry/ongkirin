-- Keep application roles and database authorization boundaries explicit.

-- These tables must remain protected even if a project was created manually
-- before the main migration was applied.
alter table public.profiles enable row level security;
alter table public.addresses enable row level security;
alter table public.cart_items enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.shipping_quotes enable row level security;
alter table public.payments enable row level security;
alter table public.invoices enable row level security;
