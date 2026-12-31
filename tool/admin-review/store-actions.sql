-- A5 only. All amounts come from the locked order. Evidence is never publicly addressable.
begin;
do $$ begin
  if inet_client_addr() is not null or to_regclass('review_local.migrations') is null then
    raise exception 'A5 socket required'; end if;
end $$;

create or replace function review_local.store_request(
  p_user_id uuid,p_session_id uuid,p_operation text,p_order_id uuid,p_payload jsonb
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
  staff boolean:=p_operation='ADM-PROOF';
  denial text;
  proof review_local.evidence;
  attachment bytea;
  category text;
  details text;
  snapshot jsonb;
  response jsonb;
  body jsonb;
  expected_total bigint;
  conflict constant jsonb:='{"outcome":"fulfillment_conflict"}';
  invalid constant jsonb:='{"outcome":"invalid_request"}';
begin
  if p_operation is null or p_operation not in ('SHOP-BALANCE','SHOP-PAY-BALANCE','SHOP-PROOF','ADM-PROOF',
    'SHOP-ISSUE','SHOP-REQUEST') or jsonb_typeof(p_payload) is distinct from 'object' then return invalid; end if;
  denial:=review_local.fulfillment_auth(p_user_id,p_session_id,staff);
  if denial is not null then return jsonb_build_object('outcome',denial); end if;
  if staff then
    perform 1 from review_local.support_operators where operator_id=p_user_id for share;
    if not found then return '{"outcome":"forbidden"}'; end if;
  end if;
  if p_operation='SHOP-BALANCE' then
    if p_order_id is not null or p_payload<>'{}' then return invalid; end if;
    select jsonb_build_object('balance',coalesce((select balance from review_local.wallet_accounts where owner_id=p_user_id),0),
      'entries',coalesce((select jsonb_agg(jsonb_build_object('invoice_number',x.invoice_number,
        'amount',x.amount,'kind',x.kind,'at',x.created_at) order by x.created_at desc,x.id desc)
      from (select w.*,o.invoice_number from review_local.wallet_entries w join public.orders o
        on o.id=w.order_id and o.user_id=w.owner_id where owner_id=p_user_id
        order by w.created_at desc,w.id desc limit 50) x),'[]'::jsonb)) into body;
  else
    if p_order_id is null then return invalid; end if;
    snapshot:=review_local.dispatch_request(p_user_id,p_session_id,
      case when staff then 'ADM-FULFILLMENT' else 'SHOP-FULFILLMENT' end,p_order_id,null);
    if snapshot->>'outcome' is distinct from 'ready' then return snapshot; end if;
    if p_operation='SHOP-PAY-BALANCE' then
      if p_payload-'total'<>'{}' or jsonb_typeof(p_payload->'total') is distinct from 'number'
        or p_payload->>'total' !~ '^[1-9][0-9]{0,15}$' then return invalid; end if;
      expected_total:=(p_payload->>'total')::bigint;
      if snapshot#>>'{data,cancellation}'='available' then
        perform review_local.spend(p_order_id,p_user_id,expected_total);
      elsif snapshot#>>'{data,status}' is distinct from 'processing' or not exists(
        select from review_local.wallet_entries where order_id=p_order_id and kind='purchase'
        and owner_id=p_user_id and amount=expected_total) then return conflict; end if;
      if not exists(select from review_local.verified_sales where order_id=p_order_id)
        then raise exception using errcode='Z4100'; end if;
      body:=jsonb_build_object('order_id',p_order_id,'total',expected_total,'status','processing');
    elsif p_operation in ('SHOP-PROOF','ADM-PROOF') then
      if p_payload<>'{}' then return invalid; end if;
      select * into proof from review_local.evidence where order_id=p_order_id and purpose=
        case when snapshot#>>'{data,status}' in ('shipped','completed') then 'complaint' else 'cancel' end;
      if not found then return '{"outcome":"not_found"}'; end if;
      body:=jsonb_build_object('order_id',p_order_id,'reason',proof.reason,'description',proof.description,
        'photo',replace(encode(proof.photo,'base64'),E'\n',''));
    else
      category:=p_payload->>'reason';
      details:=p_payload->>'description';
      if p_payload-array['reason','description','photo']<>'{}' or
        jsonb_typeof(p_payload->'description') is distinct from 'string' or
        jsonb_typeof(p_payload->'photo') is distinct from 'string' or category is null or
        (case when p_operation='SHOP-ISSUE' then category not in ('missing_package','damaged','wrong_item','incomplete')
          else category not in ('wrong_address','wrong_variant','duplicate','shipping_delay','changed_mind') end)
        or char_length(details) not between 19 and 800 or details ~* '(@|https?://|www\.|[0-9]{7})'
        or (select count(*) from regexp_split_to_table(details,'[[:space:]]+') word where word ~ '[[:alpha:]]{2,}')<10
        or length(p_payload->>'photo')>524288 then return invalid; end if;
      attachment:=decode(p_payload->>'photo','base64');
      insert into review_local.evidence(order_id,purpose,reason,description,photo)
        values(p_order_id,case when p_operation='SHOP-ISSUE' then 'complaint' else 'cancel' end,category,details,attachment)
        on conflict do nothing;
      if not found and not exists(select from review_local.evidence where order_id=p_order_id
        and reason=category and description=details and photo=attachment) then return conflict; end if;
      if p_operation='SHOP-ISSUE' then
        response:=review_local.support_request(p_user_id,p_session_id,'SHOP-SUPPORT',p_order_id,category,0);
      else
        response:=review_local.dispatch_request(p_user_id,p_session_id,p_operation,p_order_id,null);
      end if;
      if response->>'outcome' is distinct from 'ready' then raise exception using errcode='Z4100'; end if;
      return response;
    end if;
  end if;
  return jsonb_build_object('outcome','ready','as_of',clock_timestamp(),'data',body);
exception when sqlstate 'Z4100' or unique_violation then return conflict;
  when invalid_parameter_value or check_violation then return invalid;
end $$;
create or replace function public.review_store_v1(
  p_user_id uuid,p_session_id uuid,p_operation text,p_order_id uuid,p_payload jsonb
) returns jsonb language sql security invoker set search_path='' as $$
 select review_local.store_request(p_user_id,p_session_id,p_operation,p_order_id,p_payload)
$$;
revoke all on function review_local.store_request(uuid,uuid,text,uuid,jsonb),
  public.review_store_v1(uuid,uuid,text,uuid,jsonb) from public,anon,authenticated;
grant execute on function review_local.store_request(uuid,uuid,text,uuid,jsonb),
  public.review_store_v1(uuid,uuid,text,uuid,jsonb) to service_role;
commit;
