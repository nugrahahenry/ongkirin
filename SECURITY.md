# Security scanning

Pushes to `main` and `backend/henry` run a diff-scoped Strix scan through
`.github/workflows/security.yml`. The workflow can also be started manually.

The workflow requires two GitHub Actions repository secrets.

- `STRIX_LLM` contains the model identifier used by Strix.
- `LLM_API_KEY` contains the provider key used by the CI runner.

Create both values in GitHub repository settings. Never commit them to this
repository or place them in Flutter, Supabase, proxy, screenshots, or logs.

The workflow fails when Strix reports a validated vulnerability or when the
scan does not finish with status `completed`. SARIF findings are uploaded to
GitHub code scanning when the job ends.
