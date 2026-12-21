// Local disposable Postgres (PGlite) that mimics the parts of Supabase the
// migrations rely on: auth schema, auth.uid(), and the anon/authenticated/
// service_role roles. Nothing here talks to the real Supabase project.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { PGlite } from '@electric-sql/pglite';
import { pgcrypto } from '@electric-sql/pglite/contrib/pgcrypto';

const here = path.dirname(fileURLToPath(import.meta.url));
export const migrationsDir = path.resolve(here, '../migrations');

const supabaseStub = `
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then create role service_role nologin bypassrls; end if;
end $$;
create schema if not exists auth;
create table auth.users (
  id uuid primary key default gen_random_uuid(),
  email text,
  email_confirmed_at timestamptz,
  raw_user_meta_data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create or replace function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
grant usage on schema auth to anon, authenticated, service_role;
grant execute on function auth.uid() to anon, authenticated, service_role;
grant usage on schema public to anon, authenticated, service_role;
`;

export function migrationFiles() {
  return fs.readdirSync(migrationsDir).filter((f) => f.endsWith('.sql')).sort();
}

export async function freshDatabase({ upTo } = {}) {
  const db = new PGlite({ extensions: { pgcrypto } });
  await db.exec(supabaseStub);
  for (const file of migrationFiles()) {
    const sql = fs.readFileSync(path.join(migrationsDir, file), 'utf8');
    try {
      await db.exec(sql);
    } catch (error) {
      error.message = `${file}: ${error.message}`;
      throw error;
    }
    if (upTo && file.startsWith(upTo)) break;
  }
  return db;
}

export async function createUser(db, { email, confirmed = true, role = 'user' }) {
  const { rows } = await db.query(
    `insert into auth.users(email, email_confirmed_at) values ($1, $2) returning id`,
    [email, confirmed ? new Date().toISOString() : null],
  );
  const id = rows[0].id;
  // handle_new_user trigger exists on auth.users after migration 001.
  await db.query(`update public.profiles set role = $2 where id = $1`, [id, role]);
  return id;
}

// Run SQL as a given Postgres role (and optional JWT subject), like PostgREST does.
export async function asRole(db, role, sub, fn) {
  return db.transaction(async (tx) => {
    await tx.exec(`set local role ${role}`);
    await tx.query(`select set_config('request.jwt.claim.sub', $1, true)`, [sub ?? '']);
    return fn(tx);
  });
}
