-- Read-only Storage inventory for E1 review.
-- Do not use this file for bucket, object, policy, or privilege changes.

select id, name, public, file_size_limit, allowed_mime_types
from storage.buckets
order by name;

select schemaname, tablename, policyname, roles, cmd, qual, with_check
from pg_policies
where schemaname = 'storage'
  and tablename in ('buckets', 'objects')
order by tablename, policyname;

select count(*) as object_count
from storage.objects;
