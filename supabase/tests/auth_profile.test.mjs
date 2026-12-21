// Registration + profile rules (migrations 008/014/027) against real SQL.
// Supabase Auth (GoTrue) itself is not emulated: inserting into auth.users is
// exactly what GoTrue does on sign-up, so the trigger path is the real one.
// Login/refresh/logout against the real GoTrue are covered by
// supabase/verification/auth_smoke.ps1.
import test, { before } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { freshDatabase, createUser, asRole, migrationsDir } from './db.mjs';

let db;
const signUp = async (email, meta = {}, confirmed = true) => (await db.query(
  `insert into auth.users (email, email_confirmed_at, raw_user_meta_data) values ($1, $2, $3) returning id`,
  [email, confirmed ? new Date().toISOString() : null, JSON.stringify(meta)],
)).rows[0].id;
const profileOf = async (id) => (await db.query(`select full_name, phone, role from public.profiles where id = $1`, [id])).rows[0];
const asUser = (id, sql, params = []) => asRole(db, 'authenticated', id, (tx) => tx.query(sql, params));

before(async () => {
  db = await freshDatabase();
});

test('REGISTER: profile is created with role user; metadata role is ignored', async () => {
  const id = await signUp('new@test.local', { full_name: 'Budi Santoso', role: 'admin', phone: '0812-3456-7890' });
  assert.deepEqual(await profileOf(id), { full_name: 'Budi Santoso', phone: '081234567890', role: 'user' });
});

test('REGISTER: hostile or malformed metadata is sanitized and never breaks sign-up', async () => {
  const longName = 'A'.repeat(300);
  const a = await signUp('long@test.local', { full_name: `  ${longName}\u0007\n` , phone: 'abc' });
  const pa = await profileOf(a);
  assert.equal(pa.full_name.length, 100);
  assert.equal(pa.phone, null, 'invalid phone dropped instead of failing sign-up');

  const b = await signUp('ws@test.local', { full_name: 'Siti\t\t  Aminah\r\n' });
  assert.equal((await profileOf(b)).full_name, 'Siti Aminah');

  const c = await signUp('google@test.local', { name: 'Google User', avatar_url: 'https://x' });
  assert.equal((await profileOf(c)).full_name, 'Google User', 'Google OAuth "name" fallback');

  const d = await signUp('empty@test.local', {});
  assert.deepEqual(await profileOf(d), { full_name: '', phone: null, role: 'user' });

  const e = await signUp('intl@test.local', { full_name: 'X', phone: '+62 (812) 3456 7890' });
  assert.equal((await profileOf(e)).phone, '+6281234567890');
});

test('PROFILE: owner updates name/phone; values are normalized and validated', async () => {
  const id = await signUp('owner@test.local', { full_name: 'Owner' });
  const ok = await asUser(id, `update public.profiles set full_name = $2, phone = $3 where id = $1 returning full_name, phone`,
    [id, '  Owner   Baru ', '0812 1111 2222']);
  assert.deepEqual(ok.rows[0], { full_name: 'Owner Baru', phone: '081211112222' });

  const tooLong = await asUser(id, `update public.profiles set full_name = $2 where id = $1`, [id, 'B'.repeat(101)]).catch((e) => e);
  assert.match(String(tooLong.message), /profiles_full_name_length/);
  const badPhone = await asUser(id, `update public.profiles set phone = 'telepon' where id = $1`, [id]).catch((e) => e);
  assert.match(String(badPhone.message), /profiles_phone_format/);
  const shortPhone = await asUser(id, `update public.profiles set phone = '0812' where id = $1`, [id]).catch((e) => e);
  assert.match(String(shortPhone.message), /profiles_phone_format/);
  const blank = await asUser(id, `update public.profiles set full_name = '   ' where id = $1`, [id]).catch((e) => e);
  assert.match(String(blank.message), /PROFILE_NAME_REQUIRED/);
  const clear = await asUser(id, `update public.profiles set phone = '' where id = $1 returning phone`, [id]);
  assert.equal(clear.rows[0].phone, null, 'empty phone clears it');
});

test('PROFILE: role, other profiles, and anon access are all blocked', async () => {
  const me = await signUp('me@test.local', { full_name: 'Me' });
  const other = await signUp('victim@test.local', { full_name: 'Victim' });

  const escalate = await asUser(me, `update public.profiles set role = 'admin' where id = $1`, [me]).catch((e) => e);
  assert.ok(escalate instanceof Error, 'role column is not writable by clients');
  assert.equal((await profileOf(me)).role, 'user');

  const hijack = await asUser(me, `update public.profiles set full_name = 'pwned' where id = $1`, [other]);
  assert.equal(hijack.affectedRows ?? hijack.rows.length, 0);
  assert.equal((await profileOf(other)).full_name, 'Victim');

  const visible = await asUser(me, `select id from public.profiles`);
  assert.deepEqual(visible.rows.map((r) => r.id), [me], 'only own profile visible');
  const insert = await asUser(me, `insert into public.profiles (id, full_name) values (gen_random_uuid(), 'x')`).catch((e) => e);
  assert.ok(insert instanceof Error);
  const del = await asUser(me, `delete from public.profiles where id = $1`, [me]).catch((e) => e);
  assert.ok(del instanceof Error);

  const anon = await asRole(db, 'anon', null, (tx) => tx.query(`select count(*) from public.profiles`)).catch((e) => e);
  assert.ok(anon instanceof Error, 'anon cannot read profiles');
});

test('ADMIN: is_admin needs role admin AND a confirmed email', async () => {
  const confirmed = await createUser(db, { email: 'admin-ok@test.local', role: 'admin' });
  const unconfirmed = await createUser(db, { email: 'admin-no@test.local', role: 'admin', confirmed: false });
  const user = await createUser(db, { email: 'plain@test.local' });
  const check = async (id) => (await asUser(id, `select public.is_admin() as a`)).rows[0].a;
  assert.equal(await check(confirmed), true);
  assert.equal(await check(unconfirmed), false);
  assert.equal(await check(user), false);
});

test('BACKFILL: accounts that predate the trigger get a profile; re-running 027 is safe', async () => {
  await db.exec(`alter table auth.users disable trigger on_auth_user_created`);
  const orphan = await signUp('legacy@test.local', { name: 'Legacy\u0007 User' });
  await db.exec(`alter table auth.users enable trigger on_auth_user_created`);
  assert.equal(await profileOf(orphan), undefined);

  const migration = fs.readFileSync(path.join(migrationsDir, '20261222002700_auth_profile_hardening.sql'), 'utf8');
  await db.exec(migration);
  await db.exec(migration);
  assert.deepEqual(await profileOf(orphan), { full_name: 'Legacy User', phone: null, role: 'user' });
  const n = (await db.query(`select count(*)::int as n from public.profiles where id = $1`, [orphan])).rows[0].n;
  assert.equal(n, 1);
});
