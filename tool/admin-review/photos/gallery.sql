-- Local A5 only. The first gallery entry is the sole cover.
begin;
do $$ begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null then
    raise exception 'Expected local A5';
  end if;
end $$;

create table if not exists review_local.photo_receipts (
  actor uuid not null, product_id uuid not null, request_id uuid not null,
  action text not null, fingerprint bytea not null, revision bigint not null,
  created_at timestamptz not null default clock_timestamp(),
  primary key(actor,product_id,request_id)
);
alter table review_local.photo_receipts enable row level security;
revoke all on review_local.photo_receipts from public,anon,authenticated,service_role;

create or replace function ongkirin_admin.local_gallery(
  p_user_id uuid,p_session_id uuid,p_operation text,p_product_id uuid,
  p_expected text,p_request uuid,p_target uuid,p_order uuid[],p_hash text,p_file uuid
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
  base constant text := 'http://127.0.0.1:56821/storage/v1/object/public/product-photos/';
  conflict constant jsonb := '{"outcome":"catalog_conflict"}';
  invalid constant jsonb := '{"outcome":"invalid_request"}';
  ids uuid[];
  photos jsonb;
  current_revision bigint;
  current_cover text;
  first_photo text;
  previous text;
  new_url text;
  grants_found integer;
  receipt review_local.photo_receipts%rowtype;
  digest_value bytea;
  result text := 'ready';
begin
  perform 1 from auth.sessions s join auth.users u on u.id=s.user_id
    where s.id=p_session_id and s.user_id=p_user_id
      and (s.not_after is null or s.not_after>clock_timestamp())
      and (u.banned_until is null or u.banned_until<=clock_timestamp())
      and u.email_confirmed_at is not null for share of s,u;
  if not found then return '{"outcome":"auth_required"}'; end if;
  perform 1 from public.profiles p join ongkirin_admin.operator_capabilities c on c.operator_id=p.id
    where p.id=p_user_id and p.role='admin' and c.operation in ('ADM-CATALOG-L','ADM-EDIT')
    order by c.operation for share of p,c;
  get diagnostics grants_found = row_count;
  if grants_found<>2 then return '{"outcome":"forbidden"}'; end if;

  if p_operation='ADM-PHOTO-COVERS' then
    if p_order is null or cardinality(p_order) not between 1 and 100 then return invalid; end if;
    select coalesce(jsonb_agg(jsonb_build_object('id',id,'url',image_url)),'[]') into photos
      from public.products where is_demo and id=any(p_order)
      and starts_with(image_url,base||id::text||'/');
    return jsonb_build_object('outcome','ready','as_of',to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'),
      'data',jsonb_build_object('items',photos));
  end if;

  select image_url into current_cover from public.products where id=p_product_id and is_demo for update;
  if not found then return '{"outcome":"not_found"}'; end if;
  select revision into strict current_revision from ongkirin_admin.product_revisions where product_id=p_product_id;
  select coalesce(array_agg(id order by sort_order,id),'{}'),(array_agg(image_url order by sort_order,id))[1]
    into ids,first_photo from public.product_images where product_id=p_product_id;
  -- Do not silently discard legacy covers or take ownership of unrelated URLs.
  if (nullif(btrim(current_cover),'') is not null and current_cover is distinct from first_photo)
    or exists (select 1 from public.product_images where product_id=p_product_id and
      (not starts_with(image_url,base||p_product_id::text||'/') or sort_order>=1000))
    then return conflict; end if;

  if p_operation is null or p_operation not in ('ADM-PHOTO-L','ADM-PHOTO-ADD','ADM-PHOTO-REPLACE','ADM-PHOTO-SORT')
    then return invalid; end if;
  if p_operation<>'ADM-PHOTO-L' then
    if p_request is null or p_expected is null then return invalid; end if;
    digest_value := sha256(convert_to(jsonb_build_array(p_operation,p_expected,p_target,p_order,p_hash)::text,'UTF8'));
    select * into receipt from review_local.photo_receipts
      where actor=p_user_id and product_id=p_product_id and request_id=p_request;
    if found then
      if receipt.fingerprint<>digest_value then return conflict; end if;
      result := 'replayed';
    else
      if current_revision::text<>p_expected then return conflict; end if;
      if p_operation='ADM-PHOTO-SORT' then
        if p_order is null or cardinality(ids)<2 or cardinality(ids)<>cardinality(p_order)
          or not (ids @> p_order and p_order @> ids) or p_file is not null then return invalid; end if;
        -- Move outside the old range first to preserve the unique constraint.
        update public.product_images set sort_order=sort_order+1000 where product_id=p_product_id;
        update public.product_images set sort_order=array_position(p_order,id)-1 where product_id=p_product_id;
      else
        if p_hash is null or p_hash !~ '^[a-f0-9]{64}$' then return invalid; end if;
        if p_operation='ADM-PHOTO-ADD' then
          if cardinality(ids)>=8 or p_target is not null then return invalid; end if;
        elsif p_target is null or not p_target=any(ids) then return invalid;
        end if;
        -- Preflight before uploading. All authorization and version checks
        -- run again in the separate transaction publishing the stored object.
        if p_file is null then return '{"outcome":"upload"}'; end if;
        new_url := base||p_product_id::text||'/'||p_file::text||'.jpg';
        if p_operation='ADM-PHOTO-ADD' then
          insert into public.product_images(product_id,image_url,sort_order)
            select p_product_id,new_url,coalesce(max(sort_order),-1)+1
              from public.product_images where product_id=p_product_id;
        else
          select image_url into previous from public.product_images where product_id=p_product_id and id=p_target;
          update public.product_images set image_url=new_url,alt_text='' where product_id=p_product_id and id=p_target;
        end if;
      end if;
      update public.products set image_url=(select image_url from public.product_images
        where product_id=p_product_id order by sort_order,id limit 1),updated_at=clock_timestamp()
        where id=p_product_id;
      select revision into strict current_revision from ongkirin_admin.product_revisions where product_id=p_product_id;
      insert into review_local.photo_receipts(actor,product_id,request_id,action,fingerprint,revision)
        values(p_user_id,p_product_id,p_request,p_operation,digest_value,current_revision);
      result := 'applied';
    end if;
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('id',id,'url',image_url) order by sort_order,id),'[]')
    into photos from public.product_images where product_id=p_product_id;
  return jsonb_build_object('outcome','ready','as_of',to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'),
    'previous',previous,'data',jsonb_build_object('product_id',p_product_id,'revision',current_revision::text,
    'items',photos,'result',result));
end $$;
create or replace function public.admin_local_gallery(
  p_user_id uuid,p_session_id uuid,p_operation text,p_product_id uuid,
  p_expected text,p_request uuid,p_target uuid,p_order uuid[],p_hash text,p_file uuid
) returns jsonb language sql security invoker set search_path='' as $$
  select ongkirin_admin.local_gallery(p_user_id,p_session_id,p_operation,p_product_id,
    p_expected,p_request,p_target,p_order,p_hash,p_file);
$$;
revoke all on function ongkirin_admin.local_gallery(uuid,uuid,text,uuid,text,uuid,uuid,uuid[],text,uuid),
 public.admin_local_gallery(uuid,uuid,text,uuid,text,uuid,uuid,uuid[],text,uuid) from public,anon,authenticated;
grant execute on function ongkirin_admin.local_gallery(uuid,uuid,text,uuid,text,uuid,uuid,uuid[],text,uuid),
 public.admin_local_gallery(uuid,uuid,text,uuid,text,uuid,uuid,uuid[],text,uuid) to service_role;
notify pgrst,'reload schema';
commit;
