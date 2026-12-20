# Supabase setup

Use an isolated development project first. Take a backup and compare the deployed schema with DATABASE.md. No migrations were applied during development.

1. For a fresh project run supabase/migrations/202612050001_cricket_data.sql once. On an existing project check both original tables, indexes, grants, and public read policies before skipping it.
2. Apply 202612190001_workspace.sql once, then 202612190002_curators.sql once. The migrations expect their new names to be unused. Check Data API exposure for public. Confirm anon can read cricket data and cannot update it. With two test accounts exercise profile isolation on SELECT and UPSERT. Verify a normal user cannot edit any player, even via the API.
3. Enable email/password auth, set confirmation and SMTP preferences and add performanceiq://auth to allowed redirect URLs. Test sign-up, confirmation, sign-in after restart, password reset and logout on Android.
4. For a trusted curator set piq_role to curator in app_metadata using server administration only. Refresh the session. Profile then shows coverage and a role editor. Check permissions after revocation. Metadata and imported public records must be reviewed before publishing.
5. On a trusted machine install Python 3.11+ and run the following from the project root. ZIP preview does not require credentials. Use the interactive hidden prompt for uploads. Upload changes remote data and is optional.

```powershell
python -m pip install -r tools/requirements.txt
python tools/dataset.py .\psl_json.zip
$env:SUPABASE_URL='https://PROJECT.supabase.co'
python tools/dataset.py .\psl_json.zip --upload
```

Omit the path to select a file with Tk. CSV/XLSX expect match_id (positive integer) and full_data (one entire Cricsheet JSON string). For custom headers use `--id number --data payload`. A single JSON must be named with its numeric ID. XLSX cells have text limits, so prefer JSON/ZIP for large records. Preview rejects duplicate identifiers, invalid dates and some schema errors. It is not an exhaustive Cricsheet validator. The file limit is 128 MiB compressed and 768 MiB expanded. Use trusted inputs.

The importer requires the workspace migration. Backfill existing archives to populate match_lines. New players are inserted with conflict-ignore. Match and line upserts use stable keys. Directory refresh skips aggregates with smaller match counts. A limited run cannot reconstruct missing historical lines. A correction removing a player from a match needs explicit reconciliation. Batches are separate transactions, so rerun a failed import and compare data_coverage to source totals. No service key belongs on a phone.

## Existing hosted project

For the current app, sign in to https://supabase.com/dashboard/project/otwpzuezgnqnjhsurswk/settings/api-keys with an account that has access. The default build initializes Supabase automatically. For a fresh database, run PerformanceIQ_setup.sql once in the SQL Editor instead of running the three migrations separately. Check that all five tables show rowsecurity true. Add performanceiq://auth and the web app URL under Authentication > URL Configuration > Redirect URLs. Never paste a secret or service role key. CLI login is optional for this flow. For local project tooling run npm ci and npx supabase --version. Use npx supabase login only for authorized management operations.
