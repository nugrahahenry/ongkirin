# `admin-audit-v2` deployment plan

This is a preparation checklist. It does not deploy or mutate the linked
project.

## Preflight

- Confirm the target project is `ayqkjvvlsyblpekmencd`.
- Confirm the function source is from the current `backend/henry` commit.
- Confirm `SUPABASE_SECRET_KEY` or `SUPABASE_SERVICE_ROLE_KEY` exists in the
  project secret manager. Never paste its value into a terminal transcript.
- Confirm `ONGKIRIN_APP_ORIGIN` is set to the exact Web origin.
- Confirm the admin account has `profiles.role = 'admin'` through a trusted
  read-only query.

## Deploy

Run from the repository root after owner approval:

```powershell
npx --yes supabase@latest functions deploy admin-audit-v2 --project-ref ayqkjvvlsyblpekmencd
```

The function performs its own bearer validation and admin-role check, so do not
use `--no-verify-jwt`.

## Smoke checks

1. `OPTIONS` from the configured app origin returns `204`.
2. Anonymous `POST` returns `401`.
3. Authenticated non-admin `POST` returns `403 ADMIN_REQUIRED`.
4. Authenticated admin `POST` returns `200` with `catalog`, `orders`, and
   `integrity` aggregates.
5. The response contains no recipient name, phone number, shipping address,
   secret, token, or raw payment payload.
6. Supabase logs show no database mutation from this function.

The repository includes `admin_audit_v2_smoke.ps1`. Run it from PowerShell
after deployment. It prompts for the two account credentials without writing
them to disk and expects admin `200` plus user `403 ADMIN_REQUIRED`.

Example request body:

```json
{}
```

The request body is intentionally empty. The session bearer token is sent in
the `Authorization` header by the authenticated admin client.
