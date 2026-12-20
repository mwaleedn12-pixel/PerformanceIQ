-- Expose the playing XI names separately from the large ball-by-ball payload.
-- SECURITY INVOKER keeps the underlying cricket_matches RLS policy in force.
create or replace view public.cricket_match_directory
with (security_invoker = true)
as
select
  m.match_id,
  m.match_date,
  m.match_type,
  m.teams,
  m.season,
  m.venue,
  m.winner,
  m.event_name,
  m.imported_at,
  coalesce(
    array(
      select player.name
      from jsonb_each(
        coalesce(m.full_data #> '{info,players}', '{}'::jsonb)
      ) as team_players(team_name, names)
      cross join lateral jsonb_array_elements_text(team_players.names)
        as player(name)
    ),
    '{}'::text[]
  ) as lineups
from public.cricket_matches as m;

grant select on public.cricket_match_directory to anon, authenticated;
