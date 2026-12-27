alter table public.chores
  add column if not exists assigned_to_both boolean not null default false;
