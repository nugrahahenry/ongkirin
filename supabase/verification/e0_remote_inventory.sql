-- Read-only; run as authorized database operator. Do not export data rows or secrets.
select table_name,column_name,data_type,is_nullable,column_default
from information_schema.columns where table_schema='public' and table_name in
 ('profiles','products','addresses','cart_items','orders','order_items','shipping_quotes','payments','invoices','role_assignments')
order by table_name,ordinal_position;
select schemaname,tablename,policyname,roles,cmd,qual,with_check from pg_policies
where schemaname='public' and tablename in ('profiles','products','addresses','cart_items','orders','order_items','shipping_quotes','payments','invoices','role_assignments') order by tablename,policyname;
select c.relname,c.relrowsecurity,c.relforcerowsecurity from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relkind='r' order by c.relname;
select table_name,grantee,privilege_type from information_schema.role_table_grants
where table_schema='public' and grantee in ('anon','authenticated','service_role') order by table_name,grantee,privilege_type;
select n.nspname,p.proname,pg_get_function_identity_arguments(p.oid) as args,p.prosecdef,p.proacl,pg_get_functiondef(p.oid) as definition
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public' and p.proname in ('handle_new_user','is_admin','set_updated_at','set_default_address','finalize_paid_order');
select event_object_schema,event_object_table,trigger_name,action_statement from information_schema.triggers
where event_object_schema in ('public','auth') order by event_object_schema,event_object_table,trigger_name;
select schemaname,tablename,indexname,indexdef from pg_indexes where schemaname='public' order by tablename,indexname;
select t.relname as table_name,c.conname,pg_get_constraintdef(c.oid) as definition from pg_constraint c join pg_class t on t.oid=c.conrelid join pg_namespace n on n.oid=t.relnamespace where n.nspname='public' order by table_name,c.conname;
