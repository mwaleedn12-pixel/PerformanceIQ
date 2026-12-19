begin;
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
commit;
