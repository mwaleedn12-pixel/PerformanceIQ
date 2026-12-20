begin;

alter table public.player_assets
  drop column if exists model_url;

commit;
