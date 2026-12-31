// Read a reviewed classification file from stdin only. The SQL adapter is
// pinned to the isolated A5 Docker socket. No file paths, identifiers or
// provider credentials are accepted on the command line or printed to logs.
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import { sql } from '../admin-local-stack.mjs';

function check(valid) {
  if (!valid) throw new Error('Referensi A5 tidak valid');
}
function fields(row, allowed) {
  return !!row && typeof row==='object' && !Array.isArray(row) &&
    Object.keys(row).every(key=>allowed.includes(key));
}

export function importReferences(data, {apply=false,write=sql}={}) {
  check(fields(data,['accounts','cities']));
  const {accounts=[],cities=[]}=data;
  check(Array.isArray(accounts) && Array.isArray(cities) &&
    accounts.length+cities.length>0 && accounts.length+cities.length<=5000);
  const decisions=[],references=[];
  for (const row of accounts) {
    check(fields(row,['account','classification','effective_at']));
    check(typeof row.account==='string' &&
      /^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i.test(row.account));
    check(['seller','consumer'].includes(row.classification));
    check(typeof row.effective_at==='string' &&
      /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/.test(row.effective_at) &&
      Number.isFinite(Date.parse(row.effective_at)) &&
      new Date(row.effective_at).toISOString()===row.effective_at.replace('Z','.000Z'));
    decisions.push([row.account,row.effective_at,row.classification==='seller'].join('\t'));
  }
  for(const row of cities) {
    check(fields(row,['location_id','city_code']) && Number.isInteger(row.location_id) &&
      row.location_id>0 && row.location_id<=2147483647 && typeof row.city_code==='string' &&
      /^[1-9][0-9]{3}$/.test(row.city_code));
    references.push([row.location_id,row.city_code].join('\t'));
  }
  // COPY keeps data out of SQL statements. Duplicate lines in a batch fail
  // atomically. Replaying a completed batch is safe.
  const copy=(table,lines)=>lines.length
    ? '\\copy pg_temp.'+table+' from stdin\n'+lines.join('\n')+'\n\\.\n' : '';
  write(`begin;
    set local lock_timeout='3s';
    do $$ begin
      if inet_client_addr() is not null or to_regclass('review_local.migrations') is null then
        raise exception 'A5 socket required';
      end if;
    end $$;
    create temporary table decisions(account uuid,effective_at timestamptz,seller boolean not null,
      primary key(account,effective_at)) on commit drop;
    create temporary table locations(location_id integer primary key,city_code text not null) on commit drop;
${copy('decisions',decisions)}${copy('locations',references)}
    insert into review_local.seller_decisions(account,effective_at,seller)
      select account,effective_at,seller from pg_temp.decisions order by account,effective_at
      on conflict do nothing;
    select review_local.register_city(location_id,city_code) from pg_temp.locations order by location_id;
    do $$ begin
      if exists(select from pg_temp.decisions d join review_local.seller_decisions s using(account,effective_at)
        where s.seller<>d.seller or d.effective_at>now())
        or exists(select from pg_temp.locations l join review_local.city_reference r using(location_id)
          where r.disputed or r.city_code<>l.city_code)
        then raise exception 'A5 conflicting decision'; end if;
    end $$;
    ${apply===true?'commit':'rollback'};`, 'Periksa sumber analitik A5');
  return {applied:apply===true,accounts:decisions.length,cities:references.length};
}

if (process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href) {
  try {
    const [mode,...rest]=process.argv.slice(2);
    check(!process.stdin.isTTY && !rest.length && ['--check','--apply-local'].includes(mode));
    const input=readFileSync(0,'utf8').replace(/^\uFEFF/,'');
    check(input.length<=1024*1024);
    const result=importReferences(JSON.parse(input),{apply:mode==='--apply-local'});
    console.log(result.applied?'Tersimpan di A5.':'Validasi A5 lulus, rollback selesai.',
      'Keputusan akun:',result.accounts,'Lokasi:',result.cities);
  } catch {
    console.error('Impor ditolak. Periksa stack A5, format JSON, akun terdaftar, waktu efektif dan konflik referensi.');
    process.exitCode=1;
  }
}
