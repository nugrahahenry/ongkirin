# Targeted reconciliation plan for E0 migration 008

Status: proposal only. This file is not a migration and must not be passed to
`supabase db push`.

## Evidence from the remote inventory

- The effective remote schema has the nine baseline public tables.
- `public.role_assignments` is absent.
- `public.handle_new_user()` is still the baseline implementation. It creates a
  profile with the default role and does not consult a server-managed mapping.
- The `on_auth_user_created` trigger exists on `auth.users`.
- Profile RLS and the existing profile policies are enabled.

## Storage audit result

The read-only Storage query returned zero buckets and zero Storage policies.
No `product-images` bucket exists on the linked project, so E1 does not have a
Storage write surface to approve or repair at this time.

## Scope

The reconciliation is limited to the missing 008 objects. It must not replay
001–007, alter checkout tables, change payment functions, or touch Storage.

## Proposed two-stage rollout

### Stage A, schema and trigger compatibility

Run only after a fresh read-only preflight confirms the same effective state.

1. Create `public.role_assignments` with the lower-case email check, the
   `user`/`admin` role check, and the UTC timestamp default.
2. Enable RLS on the table.
3. Revoke table privileges from `public`, `anon`, and `authenticated`.
4. Grant table `SELECT` only to `service_role`.
5. Replace `public.handle_new_user()` with the 008 implementation, keeping the
   `SECURITY DEFINER` and fixed `search_path`.
6. Recreate `on_auth_user_created` so it points at the reconciled function.

Stage A must leave the mapping table empty unless Stage B is approved in the
same change window. New users therefore continue to receive the default
`user` role.

### Stage B, approved role data

This stage changes authorization state and requires separate approval.

1. Load only the role mappings already approved for this project.
2. Abort on a conflicting existing email or role. Do not use an unconditional
   overwrite.
3. Report counts only. Do not export email or auth-user rows.
4. Reconcile existing profiles only for explicitly approved mappings.
5. Verify that no other profile role changed.

## Read-only preflight before Stage A

- Confirm `to_regclass('public.role_assignments')` is null or matches the
  expected shape.
- Capture the current `handle_new_user` identity arguments, security-definer
  flag, search path, and trigger binding.
- Check RLS and effective grants for `role_assignments`.
- Count profiles by role and count auth users without returning identities.
- Confirm there is no conflicting object, trigger, or policy with the proposed
  names.

## Validation after an approved change

- A new unmapped auth user gets a `user` profile.
- An approved mapped user receives the approved role.
- A client role cannot select, insert, update, or delete
  `role_assignments`.
- `service_role` can read the mapping table.
- The existing profile RLS policies still allow only owner access plus the
  existing admin path.
- The trigger is installed once and points to the reconciled function.
- Counts of profiles and roles match the preflight except for explicitly
  approved mappings.

## Rollback

Rollback requires an approved maintenance window. Restore the prior
`handle_new_user` definition and trigger binding, then remove only the
reconciliation objects after confirming no dependent change remains. Do not
delete `role_assignments` while the reconciled trigger still references it.

## Current decision

No stage is authorized yet. E1 remains local-only until the remote baseline is
reviewed and the authorization-changing Stage B receives explicit approval.
