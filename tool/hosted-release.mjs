// Offline compiler only. No network calls, operator grants, credentials or project link.
import {createHash} from 'node:crypto';
import {mkdirSync,readFileSync,writeFileSync} from 'node:fs';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {join} from 'node:path';

const root=fileURLToPath(new URL('../',import.meta.url));
const read=name=>readFileSync(join(root,name),'utf8').replaceAll('\r\n','\n').trim();
const sha=source=>createHash('sha256').update(source).digest('hex');
const baseline={
  commit_checkout_v2:'adff40f81dbc7a3e268b327720ed9505ddf3ac7b754a50e9f1c70b42e19011e1',
  apply_verified_payment_v2:'5254490fc8adefd49509d45ca4c5725942fc557ee2ab8db12071c75fe19610d5',
  claim_payment_session:'c7119e8bb3fc2a4413375a87ae4d10656c2663cf771adfbb67dcdfb5f1c302f5',
  complete_payment_session:'3df9e5952290e940aee574aa9954aa8e6bca8d77df219baa9178b41509104923',
  mark_payment_session_unknown:'810c5cf9a5e1d4d5193d33237ef7fd248cab4f07eb72febd59041d3eaa267ac8',
};
const modules=['order-sources','sellers','commerce','marketing','cancellation','wallet',
  'order-reads','fulfillment','support','order-inbox','store-actions'];
const admin=['20261226070739_ad05_admin_read_v1','20261228152634_ad05_admin_catalog_read_v2',
  '20261230114505_ad05_admin_stock_v1','20261230120803_ad05_catalog_mutations',
  '20261230163909_ad05_admin_orders_local','20261231103000_ad05_admin_analytics'];

// Reuse the reviewed module bodies only. The disposable launcher's socket check,
// transaction boundaries and private namespace do not belong to this release.
// Pin every input, reject unexpected prologues and require a pristine target.
function operations(name,source) {
  const header=source.match(/^([\s\S]*?)\nbegin;\ndo \$\$ begin\n  if inet_client_addr\(\) is not null or to_regclass\('review_local\.migrations'\) is null[\s\S]*?end \$\$;\n/);
  if(!header || !source.endsWith('\ncommit;')) throw Error('Unexpected module: '+name);
  let body=source.slice(header[0].length,-8)
    .replaceAll('review_local','ongkirin_ops')
    .replaceAll('public.review_', 'public.ongkirin_')
    .replaceAll('a5_capture_order','ongkirin_capture_order')
    .replaceAll('local_cancelled_at','shop_cancelled_at');
  // Consent is a separate server-side decision, even for confirmed Auth users.
  // Staff have their own capability checks. No client can enroll a participant.
  const missing='not exists(select from ongkirin_ops.participants where user_id=p_user_id)';
  const denied="then return '{\"outcome\":\"forbidden\"}'; end if;";
  if(name==='fulfillment'){
    body=body.replace(/-- Preserve the original four-parameter[\s\S]*?(?=create or replace function public\.ongkirin_dispatch_v1)/,'')
      .split('create or replace function public.ongkirin_fulfillment_v1')[0]
      .replace('  if p_staff then',`  if not p_staff and ${missing} then return 'forbidden'; end if;\n  if p_staff then`);
  }
  if(name==='commerce')body=body.replace('  join ongkirin_ops.store_scope enrolled',
    '  join ongkirin_ops.participants tester on tester.user_id=o.user_id\n  join ongkirin_ops.store_scope enrolled');
  if(name==='sellers')body=body.replace("  if p_operation in ('STATUS','APPLY') then",
    `  if p_operation in ('STATUS','APPLY') then\n    if ${missing} ${denied}`);
  if(name==='marketing'){
    body=body.replace('  if not exists(select from public.profiles where id=p_user_id',
      `  if ${missing} ${denied}\n  if not exists(select from public.profiles where id=p_user_id`)
      .replace(/^delete from ongkirin_ops\.visits?(_keys)? where day<.*;$/gm,'')
      .replace(/create table if not exists ongkirin_ops\.scenario_report \([\s\S]*?\n\);/,'')
      .replace('alter table ongkirin_ops.scenario_report enable row level security;','')
      .replace(',\n  ongkirin_ops.scenario_report from public',' from public')
      .replace(",'scenario_report'",'')
      .replace("jsonb_build_object('scenario',(select s.summary from ongkirin_ops.scenario_report s where singleton))","'{}'::jsonb");
  }
  if(name==='sellers')body=body.replace('create table if not exists ongkirin_ops.seller_reviewers', [
    'alter table ongkirin_ops.operator enable row level security;',
    'revoke all on ongkirin_ops.operator from public,anon,authenticated,service_role;',
    'create table if not exists ongkirin_ops.seller_reviewers'].join('\n'));
  if(['commerce','sellers','marketing','fulfillment'].includes(name) && !body.includes('ongkirin_ops.participants'))
    throw Error('Missing participant boundary: '+name);
  if(/review_local|public\.review_|scenario_report|inet_client_addr|^delete from |^commit;|^rollback;|^begin;/im.test(body))
    throw Error('Unexpected local statement: '+name);
  return body.trim();
}

export function candidate() {
  const input=[...admin.map(n=>'supabase/migrations/'+n+'.sql'),...modules.map(n=>'tool/admin-review/'+n+'.sql')];
  const pins=JSON.parse(read('supabase/verification/hosted_inputs.json'));
  const sections=input.map((path,i)=>{
    const source=read(path);
    if(sha(source)!==pins[path])throw Error('Review SQL changes before releasing '+path);
    return '-- Source: '+path+'\n'+(i<admin.length?source:operations(modules[i-admin.length],source));
  });
  const inventory=read('supabase/verification/hosted_release_inventory.sql').replace(/;$/,'');
  const guard=`do $guard$
declare inventory jsonb;
begin
  select hosted_inventory into inventory from (\n${inventory}\n) as s;
  if inventory->'rpc_sha256' is distinct from '${JSON.stringify(baseline)}'::jsonb
     or inventory->'tables_missing_or_no_rls' <> '[]'::jsonb
     or inventory->'unexpected_grants_or_overloads' <> '[]'::jsonb
     or (inventory->>'unsafe_order_writes')::boolean
     or (inventory->>'auth_lock_privileges')::boolean is not true
     or (inventory->>'admin_schema')::boolean or (inventory->>'operations_schema')::boolean
     or (inventory->>'review_schema')::boolean
     or exists(select from pg_attribute where attrelid='public.orders'::regclass and attname='shop_cancelled_at' and not attisdropped)
     or exists(select from pg_trigger where tgrelid='public.e3_checkout_requests'::regclass and tgname in ('a5_capture_order','ongkirin_capture_order'))
  then raise exception 'Unexpected baseline. Audit target and stop.'; end if;
end $guard$;`;
  return ['-- Candidate for an owner-approved isolated demo only. No Auth bootstrap.',
    'begin;', "set local lock_timeout='3s';", "set local statement_timeout='90s';",guard,
    'create schema ongkirin_ops;',
    'revoke all on schema ongkirin_ops from public,anon,authenticated,service_role;',
    'alter default privileges in schema ongkirin_ops revoke execute on functions from public;',
    'create table ongkirin_ops.participants(user_id uuid primary key references public.profiles(id) on delete cascade);',
    'alter table ongkirin_ops.participants enable row level security;',
    ...sections,read('supabase/verification/hosted_assertions.sql'),
    "notify pgrst,'reload schema';"].join('\n\n')+'\n';
}

if(process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href){
  const sql=candidate();
  const target=join(root,'.dart_tool','hosted-release');
  mkdirSync(target,{recursive:true});
  for(const mode of ['rollback','commit']){
    const name=mode==='rollback'?'rehearse.sql':'candidate.sql';
    const content=sql+mode+';\n';
    writeFileSync(join(target,name),content);
    console.log(name,sha(content));
  }
}
