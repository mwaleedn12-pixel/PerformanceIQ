create table if not exists public.analyst_usage (
  user_id uuid not null references auth.users(id) on delete cascade,
  usage_day date not null default current_date,
  calls integer not null default 0 check (calls >= 0),
  primary key (user_id, usage_day)
);

alter table public.analyst_usage enable row level security;
revoke all on public.analyst_usage from anon, authenticated;

create or replace function public.consume_analyst_quota(p_limit integer default 20)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_calls integer;
begin
  if auth.uid() is null or p_limit < 1 or p_limit > 100 then
    return false;
  end if;

  insert into public.analyst_usage(user_id, usage_day, calls)
  values (auth.uid(), current_date, 1)
  on conflict (user_id, usage_day) do update
    set calls = public.analyst_usage.calls + 1
    where public.analyst_usage.calls < p_limit
  returning calls into v_calls;

  return v_calls is not null;
end;
$$;

revoke all on function public.consume_analyst_quota(integer) from public, anon;
grant execute on function public.consume_analyst_quota(integer) to authenticated;
