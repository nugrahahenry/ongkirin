# E3 checkout idempotency lock candidate

The current `commit_checkout_v2` RPC has sequential replay protection through
`(user_id, idempotency_key)`, but its first lookup happens before any row lock.
Two concurrent requests using the same key with different quotes can therefore
lock different quote rows before competing on the unique key.

The next hand-authored migration should lock the owner row immediately after
the null-key validation and before the first `e3_checkout_requests` lookup.

```sql
declare
  owner_exists boolean;
begin
  if p_user_id is null or p_quote_id is null or p_idempotency_key is null then
    raise exception using errcode = '22023', message = 'E3_INVALID_CHECKOUT_KEY';
  end if;

  select true into owner_exists
  from public.profiles
  where id = p_user_id
  for update;
  if coalesce(owner_exists, false) = false then
    raise exception using errcode = 'P0001', message = 'E3_USER_NOT_FOUND';
  end if;

  -- Existing idempotency lookup continues here.
```

Generate the migration with the Supabase CLI when it is available. Do not edit
or replay migration `20261219001800_e3_commit_checkout_v2.sql`, because it is
already part of the applied history. Apply the new migration remotely only
after owner approval and a disposable PostgreSQL concurrency test.
