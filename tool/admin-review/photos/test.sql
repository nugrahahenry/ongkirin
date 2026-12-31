-- Run after gallery.sql in a rollback-only test (see check.mjs).
do $test$
declare
  actor uuid := gen_random_uuid();
  session_id uuid := gen_random_uuid();
  product uuid := gen_random_uuid();
  req uuid := gen_random_uuid();
  file_id uuid := gen_random_uuid();
  rev text;
  r jsonb;
  first_id uuid;
  second_id uuid;
  cover text;
  rpc constant text := 'public.admin_local_gallery(uuid,uuid,text,uuid,text,uuid,uuid,uuid[],text,uuid)';
begin
  if has_function_privilege('anon',rpc,'EXECUTE') or has_function_privilege('authenticated',rpc,'EXECUTE')
    or not has_function_privilege('service_role',rpc,'EXECUTE') then raise exception 'RPC privileges'; end if;
  insert into auth.users(id,email,email_confirmed_at) values(actor,actor::text||'@example.invalid',now());
  insert into auth.sessions(id,user_id,not_after) values(session_id,actor,now()+interval '5 minutes');
  insert into public.products(id,name,slug,price,weight_grams,stock,is_demo,is_active)
    values(product,'Photo fixture','photo-'||product,100,12,8,true,false);
  r:=public.admin_local_gallery(actor,session_id,'ADM-PHOTO-L',product,null,null,null,null,null,null);
  if r->>'outcome' is distinct from 'forbidden' then raise exception 'Missing role'; end if;
  update public.profiles set role='admin' where id=actor;
  insert into ongkirin_admin.operator_capabilities(operator_id,operation) values(actor,'ADM-EDIT'),(actor,'ADM-CATALOG-L');
  r:=public.admin_local_gallery(actor,session_id,'ADM-PHOTO-L',product,null,null,null,null,null,null);
  rev:=r#>>'{data,revision}';
  if rev is null then raise exception 'Missing revision'; end if;
  r:=public.admin_local_gallery(actor,session_id,'ADM-PHOTO-ADD',product,rev,req,null,null,repeat('a',64),null);
  if r->>'outcome' is distinct from 'upload' then raise exception 'Preflight'; end if;
  r:=public.admin_local_gallery(actor,session_id,'ADM-PHOTO-ADD',product,rev,req,null,null,repeat('a',64),file_id);
  first_id:=(r#>>'{data,items,0,id}')::uuid;
  r:=public.admin_local_gallery(actor,session_id,'ADM-PHOTO-ADD',product,rev,req,null,null,repeat('a',64),null);
  if r#>>'{data,result}' is distinct from 'replayed' then raise exception 'Repeat'; end if;
  r:=public.admin_local_gallery(actor,session_id,'ADM-PHOTO-ADD',product,rev,req,null,null,repeat('b',64),null);
  if r->>'outcome' is distinct from 'catalog_conflict' then raise exception 'Mismatch'; end if;
  r:=public.admin_local_gallery(actor,session_id,'ADM-PHOTO-ADD',product,rev,gen_random_uuid(),null,null,repeat('a',64),null);
  if r->>'outcome' is distinct from 'catalog_conflict' then raise exception 'Stale'; end if;
  select revision into rev from ongkirin_admin.product_revisions where product_id=product;
  r:=public.admin_local_gallery(actor,session_id,'ADM-PHOTO-ADD',product,rev,gen_random_uuid(),null,null,repeat('b',64),gen_random_uuid());
  second_id:=(r#>>'{data,items,1,id}')::uuid;
  rev:=r#>>'{data,revision}';
  r:=public.admin_local_gallery(actor,session_id,'ADM-PHOTO-SORT',product,rev,gen_random_uuid(),null,array[second_id,second_id],null,null);
  if r->>'outcome' is distinct from 'invalid_request' then raise exception 'Duplicate order'; end if;
  r:=public.admin_local_gallery(actor,session_id,'ADM-PHOTO-SORT',product,rev,gen_random_uuid(),null,array[second_id,first_id],null,null);
  if r#>>'{data,items,0,id}' is distinct from second_id::text then raise exception 'Reorder'; end if;
  rev:=r#>>'{data,revision}';
  r:=public.admin_local_gallery(actor,session_id,'ADM-PHOTO-REPLACE',product,rev,gen_random_uuid(),gen_random_uuid(),null,repeat('b',64),gen_random_uuid());
  if r->>'outcome' is distinct from 'invalid_request' then raise exception 'Foreign target'; end if;
  file_id:=gen_random_uuid();
  r:=public.admin_local_gallery(actor,session_id,'ADM-PHOTO-REPLACE',product,rev,gen_random_uuid(),second_id,null,repeat('c',64),file_id);
  select image_url into cover from public.products where id=product and stock=8;
  if cover is null or cover is distinct from r#>>'{data,items,0,url}' or cover not like '%'||file_id::text||'.jpg'
    or (select count(*) from review_local.photo_receipts where product_id=product)<>4 then raise exception 'Cover sync'; end if;
  delete from auth.sessions where id=session_id;
  r:=public.admin_local_gallery(actor,session_id,'ADM-PHOTO-L',product,null,null,null,null,null,null);
  if r->>'outcome' is distinct from 'auth_required' then raise exception 'Revoked session'; end if;
end $test$;
