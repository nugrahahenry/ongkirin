-- Read-only diagnostics after candidate schema exists. Run via trusted operator.
-- Zero rows expected for violations. Never expose result rows to app clients.
select id from public.products where reserved_stock < 0 or reserved_stock > stock;
select p.id,p.reserved_stock,coalesce(r.held,0) as ledger_held
from public.products p left join (
 select product_id,sum(quantity) held from public.e3_inventory_reservations where status='held' group by product_id
) r on r.product_id=p.id where p.reserved_stock<>coalesce(r.held,0);
select o.id from public.orders o where checkout_version=2 and (
 not exists (select 1 from public.order_items i where i.order_id=o.id) or
 not exists (select 1 from public.shipping_quotes q where q.order_id=o.id and q.is_selected) or
 not exists (select 1 from public.invoices i where i.order_id=o.id) or
 not exists (select 1 from public.e3_checkout_requests r where r.order_id=o.id) or
 not exists (select 1 from public.e3_payment_sessions s where s.order_id=o.id));
select o.id from public.orders o where o.checkout_version=2 and o.payment_status='paid' and not o.fulfillment_review
 and (not exists (select 1 from public.e3_inventory_reservations r where r.order_id=o.id)
      or exists (select 1 from public.e3_inventory_reservations r where r.order_id=o.id and r.status<>'consumed'));
select o.id from public.orders o join public.invoices i on i.order_id=o.id
 where o.checkout_version=2 and o.payment_status='paid' and not o.fulfillment_review and i.status<>'paid';
select o.id from public.orders o join public.e3_checkout_requests r on r.order_id=o.id
 where r.active_cart_claim and (o.payment_status='paid' or o.status='cancelled') and not o.fulfillment_review;
-- Inspect stale holds: NOT a release command.
select order_id, min(review_after) due_at from public.e3_inventory_reservations where status='held' and review_after<now() group by order_id;
-- Inspect RLS and ACLs (expected: RLS on, no anon/authenticated table privileges).
select c.relname,c.relrowsecurity from pg_class c join pg_namespace n on n.oid=c.relnamespace
 where n.nspname='public' and c.relname like 'e3\_%' escape '\' and c.relkind='r';
select table_name,grantee,privilege_type from information_schema.table_privileges
 where table_schema='public' and table_name like 'e3\_%' escape '\' and grantee in ('anon','authenticated','PUBLIC');
select column_name,grantee,privilege_type from information_schema.column_privileges
 where table_schema='public' and table_name='cart_items' and grantee in ('anon','authenticated','PUBLIC')
 and privilege_type in ('INSERT','UPDATE') order by grantee,column_name;

-- Atomic cart RPCs are the only E3 quantity mutation path when the feature
-- flag is enabled. Authenticated can execute them, while guest and service
-- role callers cannot use them as an app-user mutation surface.
select routine_name,grantee,privilege_type
from information_schema.routine_privileges
where routine_schema='public'
  and routine_name in ('increment_cart_item','set_cart_item_quantity','commit_checkout_v2',
                       'claim_payment_session','complete_payment_session','mark_payment_session_unknown',
                       'apply_verified_payment_v2')
order by routine_name,grantee,privilege_type;

select has_function_privilege('authenticated','public.commit_checkout_v2(uuid,uuid,uuid)','EXECUTE') = false
       as commit_auth_denied,
       has_function_privilege('anon','public.commit_checkout_v2(uuid,uuid,uuid)','EXECUTE') = false
       as commit_anon_denied,
       has_function_privilege('service_role','public.commit_checkout_v2(uuid,uuid,uuid)','EXECUTE')
       as commit_service_allowed;

select has_function_privilege('authenticated','public.claim_payment_session(uuid,uuid)','EXECUTE') = false
       and has_function_privilege('anon','public.claim_payment_session(uuid,uuid)','EXECUTE') = false
       and has_function_privilege('service_role','public.claim_payment_session(uuid,uuid)','EXECUTE')
       as payment_claim_service_only,
       has_function_privilege('authenticated','public.complete_payment_session(uuid,uuid,bigint,text,text,text,timestamptz)','EXECUTE') = false
       and has_function_privilege('anon','public.complete_payment_session(uuid,uuid,bigint,text,text,text,timestamptz)','EXECUTE') = false
       and has_function_privilege('service_role','public.complete_payment_session(uuid,uuid,bigint,text,text,text,timestamptz)','EXECUTE')
       as payment_complete_service_only,
       has_function_privilege('authenticated','public.mark_payment_session_unknown(uuid,uuid,bigint,text)','EXECUTE') = false
       and has_function_privilege('anon','public.mark_payment_session_unknown(uuid,uuid,bigint,text)','EXECUTE') = false
       and has_function_privilege('service_role','public.mark_payment_session_unknown(uuid,uuid,bigint,text)','EXECUTE')
       as payment_unknown_service_only;

select has_function_privilege('authenticated','public.apply_verified_payment_v2(uuid,text,text,text,bigint,text,text,text,boolean)','EXECUTE') = false
       and has_function_privilege('anon','public.apply_verified_payment_v2(uuid,text,text,text,bigint,text,text,text,boolean)','EXECUTE') = false
       and has_function_privilege('service_role','public.apply_verified_payment_v2(uuid,text,text,text,bigint,text,text,text,boolean)','EXECUTE')
       as payment_reconciliation_service_only;
