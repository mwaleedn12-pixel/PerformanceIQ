create or replace function public.save_profile_report(
  p_old_title text,
  p_title text,
  p_content text,
  p_delete boolean default false
)
returns boolean
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_settings jsonb;
  v_reports jsonb;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;
  if p_old_title is null and p_delete then
    return false;
  end if;
  if not p_delete and (p_title is null or length(trim(p_title)) = 0 or p_content is null) then
    raise exception 'Report title and content are required';
  end if;

  select settings into v_settings
  from public.profiles where user_id = auth.uid() for update;

  if not found then
    if p_delete then return true; end if;
    insert into public.profiles(user_id, settings)
    values (auth.uid(), jsonb_build_object('reports', jsonb_build_object(p_title, p_content)));
    return true;
  end if;

  v_reports := coalesce(v_settings->'reports', '{}'::jsonb);
  if not p_delete and p_title <> coalesce(p_old_title, '') and v_reports ? p_title then
    return false;
  end if;

  v_reports := v_reports - coalesce(p_old_title, '');
  if not p_delete then
    v_reports := v_reports || jsonb_build_object(p_title, p_content);
  end if;
  update public.profiles
  set settings = jsonb_set(coalesce(v_settings, '{}'::jsonb), '{reports}', v_reports, true),
      updated_at = now()
  where user_id = auth.uid();
  return true;
end;
$$;

revoke all on function public.save_profile_report(text, text, text, boolean) from public, anon;
grant execute on function public.save_profile_report(text, text, text, boolean) to authenticated;
