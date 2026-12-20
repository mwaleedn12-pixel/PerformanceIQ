# Analyst and reporting

The Analyst tab supports explicit metric queries such as “Most wickets” or “Highest strike rate”. These use the current rankings source. Recognized full player names such as “Babar Azam form” retrieve bundled PSL totals, recent scores and consistency. Unsupported questions receive guidance. This is a deterministic lookup with limited language understanding. Match reports and comparison summaries are generated locally and can be saved without an AI key.

## Optional AI summaries

Review supabase/functions/analyst/index.ts. Deploy the function named analyst to a configured test project with JWT verification. Set AI_CHAT_URL to a trusted HTTPS chat-completions endpoint, AI_MODEL to a model supported by that endpoint, and AI_API_KEY in the Edge Function secret store. Never set these in Flutter. The function uses the project URL and anonymous key supplied by the Edge environment. It validates the current user and allowlists metrics, fetches its own top five ranking rows, and supplies public names, values and sample counts only. Configure provider spending limits before opening to the public.

Apply `supabase/migrations/202612210001_analyst_daily_quota.sql` before deploying the updated function. It limits each signed-in user to 20 provider requests per UTC date; usage is checked atomically in Postgres.

With the same deployment and `AI_ENABLED=true`, signed-in users can request a grounded summary of a generated match report. Report text is limited to 12,000 characters by the function and consumes the same daily per-user quota.

Add `--dart-define=AI_ENABLED=true` to the Supabase launch command and sign in. A successful response displays an AI summary with source rows. Provider or network failure leaves local facts visible. Verify number fidelity against the table. Provider output may be inaccurate. No external AI provider was invoked or verified during this build.
