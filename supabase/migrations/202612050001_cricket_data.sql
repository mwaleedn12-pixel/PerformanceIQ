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

drop policy if exists "Public can read Cricsheet matches" on public.cricket_matches;
create policy "Public can read Cricsheet matches"
  on public.cricket_matches for select to anon, authenticated using (true);

drop policy if exists "Public can read Cricsheet players" on public.cricket_players;
create policy "Public can read Cricsheet players"
  on public.cricket_players for select to anon, authenticated using (true);

grant select on public.cricket_matches, public.cricket_players to anon, authenticated;
grant all on public.cricket_matches, public.cricket_players to service_role;
