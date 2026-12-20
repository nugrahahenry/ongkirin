-- E2 REVIEW CANDIDATE. Apply with 014 after baseline reconciliation.
-- Personal transaction data remains owner-only, including for app admins.
-- No change to trusted service_role checkout, payment or webhook privileges.
-- Preflight must identify unexpected policies or column-level grants first.
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.shipping_quotes enable row level security;
alter table public.payments enable row level security;
alter table public.invoices enable row level security;

revoke all on table public.orders, public.order_items, public.shipping_quotes,
  public.payments, public.invoices from public, anon, authenticated;
grant select on table public.orders, public.order_items, public.shipping_quotes,
  public.invoices to authenticated;
-- Eliminate legacy column-level grants as well as table-level SELECT.
revoke all privileges (id, order_id, provider, transaction_id, snap_token,
  payment_type, status, paid_at, raw_response, created_at, updated_at)
  on table public.payments from public, anon, authenticated;
-- Only display-safe payment metadata. Client must request explicit columns.
grant select (id, order_id, provider, payment_type, status, paid_at, created_at, updated_at)
  on table public.payments to authenticated;
grant all on table public.orders, public.order_items, public.shipping_quotes,
  public.payments, public.invoices to service_role;

drop policy if exists orders_own_read on public.orders;
create policy orders_own_read on public.orders for select to authenticated
  using (user_id = (select auth.uid()));
drop policy if exists order_items_own_read on public.order_items;
create policy order_items_own_read on public.order_items for select to authenticated
  using (exists (select 1 from public.orders o where o.id = order_items.order_id and o.user_id = (select auth.uid())));
drop policy if exists shipping_quotes_own_read on public.shipping_quotes;
create policy shipping_quotes_own_read on public.shipping_quotes for select to authenticated
  using (exists (select 1 from public.orders o where o.id = shipping_quotes.order_id and o.user_id = (select auth.uid())));
drop policy if exists payments_own_read on public.payments;
create policy payments_own_read on public.payments for select to authenticated
  using (exists (select 1 from public.orders o where o.id = payments.order_id and o.user_id = (select auth.uid())));
drop policy if exists invoices_own_read on public.invoices;
create policy invoices_own_read on public.invoices for select to authenticated
  using (exists (select 1 from public.orders o where o.id = invoices.order_id and o.user_id = (select auth.uid())));
