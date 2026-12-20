begin;

drop function if exists public.rankings(text, text, text);

create function public.rankings(
  fmt text default null,
  event_filter text default null,
  yr text default null,
  from_date date default null,
  thru_date date default null
)
returns table(
  player_id text,
  name text,
  matches bigint,
  runs bigint,
  wickets bigint,
  average numeric,
  strike_rate numeric,
  economy numeric,
  fours bigint,
  sixes bigint,
  catches bigint,
  balls bigint,
  legal bigint,
  consistency numeric,
  recent numeric
)
language sql
stable
security invoker
set search_path = ''
as $$
  with a as (
    select
      l.*,
      row_number() over (
        partition by l.player_id
        order by m.match_date desc, m.match_id desc
      ) as rn
    from public.match_lines l
    join public.cricket_matches m using (match_id)
    where (fmt is null or m.match_type = fmt)
      and (event_filter is null or m.event_name = event_filter)
      and (yr is null or m.season = yr)
      and (from_date is null or m.match_date >= from_date)
      and (thru_date is null or m.match_date <= thru_date)
  )
  select
    a.player_id,
    p.name,
    count(*),
    sum(a.runs),
    sum(a.wickets),
    sum(a.runs)::numeric / nullif(sum(a.outs), 0),
    100.0 * sum(a.runs) / nullif(sum(a.balls), 0),
    6.0 * sum(a.conceded) / nullif(sum(a.legal), 0),
    sum(a.fours),
    sum(a.sixes),
    sum(a.catches),
    sum(a.balls),
    sum(a.legal),
    case
      when count(*) filter (where a.balls > 0) >= 5 then
        100 / (1 + stddev_pop(a.runs) filter (where a.balls > 0)
          / nullif(avg(a.runs) filter (where a.balls > 0), 0))
    end,
    avg(a.runs) filter (where rn <= 5 and a.balls > 0)
  from a
  join public.cricket_players p using (player_id)
  group by a.player_id, p.name;
$$;

create function public.team_rankings(
  fmt text default null,
  event_filter text default null,
  yr text default null,
  from_date date default null,
  thru_date date default null,
  minimum integer default 1
)
returns table(team text, wins bigint, matches bigint, win_rate numeric)
language sql
stable
security invoker
set search_path = ''
as $$
  with eligible as (
    select m.winner, t.team
    from public.cricket_matches m
    cross join lateral unnest(m.teams) as t(team)
    where m.winner is not null
      and m.winner = any (m.teams)
      and (fmt is null or m.match_type = fmt)
      and (event_filter is null or m.event_name = event_filter)
      and (yr is null or m.season = yr)
      and (from_date is null or m.match_date >= from_date)
      and (thru_date is null or m.match_date <= thru_date)
  )
  select
    e.team,
    count(*) filter (where e.winner = e.team),
    count(*),
    100.0 * count(*) filter (where e.winner = e.team) / nullif(count(*), 0)
  from eligible e
  group by e.team
  having count(*) >= minimum;
$$;

commit;
