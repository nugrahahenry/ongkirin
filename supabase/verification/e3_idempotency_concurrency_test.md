# E3 idempotency concurrency test

This is a disposable PostgreSQL test. It must run against a database seeded
with two unexpired checkout quotes for the same user, `QUOTE_A` and `QUOTE_B`,
and the same valid cart context. Replace every placeholder with fixture UUIDs.
Do not run it against the linked production project.

The test uses two `psql` sessions. Keep the first transaction open while the
second session starts.

## Session A

```sql
begin;

select public.commit_checkout_v2(
  :'user_id'::uuid,
  :'quote_a'::uuid,
  :'idempotency_key'::uuid
);

-- Keep the owner-row lock held while Session B starts.
select pg_sleep(5);
commit;
```

Session A should return `idempotent_replay: false` and create one order.

## Session B

Start this while Session A is sleeping.

```sql
select public.commit_checkout_v2(
  :'user_id'::uuid,
  :'quote_b'::uuid,
  :'idempotency_key'::uuid
);
```

Session B should wait for Session A to commit, then fail with
`E3_IDEMPOTENCY_CONFLICT`. It must not create a second order or reservation.

Run the read-only reconciliation audit after both sessions finish. The
idempotency, quote-to-order, reservation, and cart-claim violation queries must
return zero rows.

For a same-quote retry, run Session B with `quote_a`. It should return the
original order with `idempotent_replay: true`.
