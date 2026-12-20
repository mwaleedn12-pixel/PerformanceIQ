-- PerformanceIQ: run once on a fresh Supabase project only.
begin;
-- 202612050001_cricket_data.sql
-- Public Cricsheet match data. The API only grants SELECT to client roles;
-- ingestion uses the server-side secret key and must never run in the app.
create table if not exists public.cricket_matches (
  match_id bigint primary key,
  match_date date not null,
  gender text,
  match_type text not null,
  season text,
  event_name text,
  venue text,
  city text,
  teams text[] not null default '{}',
  winner text,
  outcome jsonb,
  full_data jsonb not null,
  source_name text not null default 'Cricsheet',
  source_license text not null default 'Open Data Commons Attribution License (ODC-By 1.0)',
  imported_at timestamptz not null default now()
);

create index if not exists cricket_matches_date_idx on public.cricket_matches (match_date desc);
create index if not exists cricket_matches_type_idx on public.cricket_matches (match_type);
create index if not exists cricket_matches_teams_idx on public.cricket_matches using gin (teams);

create table if not exists public.cricket_players (
  player_id text primary key,
  name text not null,
  teams text[] not null default '{}',
  formats text[] not null default '{}',
  first_year integer,
  last_year integer,
  match_count integer not null default 0,
  country text,
  role text,
  batting_style text,
  bowling_style text,
  source_name text not null default 'Cricsheet',
  source_license text not null default 'Open Data Commons Attribution License (ODC-By 1.0)',
  imported_at timestamptz not null default now()
);

create index if not exists cricket_players_name_idx on public.cricket_players (lower(name));
create index if not exists cricket_players_formats_idx on public.cricket_players using gin (formats);

alter table public.cricket_matches enable row level security;
alter table public.cricket_players enable row level security;

create policy "Public can read Cricsheet matches"
  on public.cricket_matches for select to anon, authenticated using (true);

create policy "Public can read Cricsheet players"
  on public.cricket_players for select to anon, authenticated using (true);

grant select on public.cricket_matches, public.cricket_players to anon, authenticated;
grant all on public.cricket_matches, public.cricket_players to service_role;
-- 202612190001_workspace.sql
create table public.profiles (
 user_id uuid primary key references auth.users on delete cascade default auth.uid(),
 settings jsonb not null default '{}' check(jsonb_typeof(settings)='object'),
 updated_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
create policy own_profile on public.profiles for all to authenticated
 using ((select auth.uid())=user_id) with check ((select auth.uid())=user_id);
revoke all on public.profiles from anon, authenticated;
grant select,insert,update,delete on public.profiles to authenticated;

create table public.player_assets (
 player_id text primary key references public.cricket_players,
 display_name text not null, portrait_url text, full_body_url text, model_url text,
 thumbnail_url text, source text not null, license text not null,
 attribution text not null, last_updated timestamptz default now()
);
alter table public.player_assets enable row level security;
create policy read_assets on public.player_assets for select using(true);
grant select on public.player_assets to anon,authenticated;
revoke insert,update,delete on public.player_assets from anon,authenticated;

create table public.match_lines (
 match_id bigint references public.cricket_matches,
 player_id text references public.cricket_players,
 team text not null, runs int not null, balls int not null, outs int not null,
 wickets int not null, legal int not null, conceded int not null,
 fours int not null, sixes int not null, catches int not null,
 primary key(match_id,player_id)
);
create index lines_player on public.match_lines(player_id);
alter table public.match_lines enable row level security;
create policy read_lines on public.match_lines for select using(true);
grant select on public.match_lines to anon,authenticated;
revoke insert,update,delete on public.match_lines from anon,authenticated;
grant all on public.match_lines, public.player_assets to service_role;

create function public.refresh_directory() returns void language sql security invoker set search_path='' as $$
 update public.cricket_players p set teams=q.teams,formats=q.formats,
 match_count=q.n,first_year=q.first_year,last_year=q.last_year
 from (select l.player_id,array_agg(distinct team order by team) teams,
 array_agg(distinct match_type order by match_type) formats,count(*) n,
 min(extract(year from match_date)) first_year,max(extract(year from match_date)) last_year
 from public.match_lines l join public.cricket_matches m using(match_id)
 group by l.player_id) q where q.player_id=p.player_id and q.n>=p.match_count;
$$;
revoke execute on function public.refresh_directory() from public,anon,authenticated;
grant execute on function public.refresh_directory() to service_role;

create function public.rankings(fmt text default null, event_filter text default null, yr text default null)
returns table(player_id text, name text, matches bigint,runs bigint,wickets bigint,average numeric,
 strike_rate numeric,economy numeric,fours bigint,sixes bigint,catches bigint,balls bigint,legal bigint,
 consistency numeric, recent numeric)
language sql stable security invoker set search_path='' as $$
 with a as (select l.*,row_number() over(partition by l.player_id order by m.match_date desc,m.match_id desc) rn
 from public.match_lines l join public.cricket_matches m using(match_id)
 where (fmt is null or m.match_type=fmt) and (event_filter is null or m.event_name=event_filter)
 and (yr is null or m.season=yr))
 select a.player_id,p.name,count(*),sum(a.runs),sum(a.wickets),
 sum(a.runs)::numeric/nullif(sum(a.outs),0),100.0*sum(a.runs)/nullif(sum(a.balls),0),
 6.0*sum(a.conceded)/nullif(sum(a.legal),0),sum(a.fours),sum(a.sixes),sum(a.catches),
 sum(a.balls),sum(a.legal),
 case when count(*) filter(where a.balls>0)>=5 then 100/(1+stddev_pop(a.runs) filter(where a.balls>0)/nullif(avg(a.runs) filter(where a.balls>0),0)) end,
 avg(a.runs) filter(where rn<=5 and a.balls>0)
 from a join public.cricket_players p using(player_id) group by a.player_id,p.name;
$$;
-- 202612190002_curators.sql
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
select tablename, rowsecurity from pg_tables where schemaname = 'public' order by tablename;
