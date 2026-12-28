# Security checks

Pushes to `main` and `backend/henry` run the security workflow. It checks
tracked files for credentials, runs backend contract tests, and checks the
RajaOngkir proxy syntax. The runner has read-only repository access and the
checks run offline without application or provider credentials.

Run `node tool/check_tracked_secrets.mjs` locally to check the Git index.
The check rejects tracked environment files except templates named
`.env.example`, `.env.sample`, or `.env.template`. It checks text in tracked
files, including templates, for common Ongkirin credential formats and private
key headers. Failures report filenames only. This check covers the indexed
snapshot and the known patterns. It does not scan Git history.
