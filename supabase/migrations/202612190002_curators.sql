begin;
-- Only an operator using a trusted Admin API may set app_metadata.
grant update(country,role,batting_style,bowling_style) on public.cricket_players to authenticated;
create policy curator_profile on public.cricket_players for update to authenticated
using (((select auth.jwt())->'app_metadata'->>'piq_role')='curator')
with check (((select auth.jwt())->'app_metadata'->>'piq_role')='curator');
create view public.data_coverage with (security_invoker=true) as
select count(*) as matches,max(imported_at) as last_import,max(match_date) as latest_match,
 (select count(*) from public.cricket_players) as players,
 (select count(*) from public.cricket_players where role is null) as missing_roles,
 (select count(distinct match_id) from public.match_lines) as ranked_matches
from public.cricket_matches;
grant select on public.data_coverage to authenticated;
commit;
