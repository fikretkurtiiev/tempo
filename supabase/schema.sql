create table if not exists public.time_entries (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references auth.users(id) on delete cascade,
  started_at  timestamptz not null,
  ended_at    timestamptz,
  entry_date  date not null,
  created_at  timestamptz not null default now()
);

create index if not exists time_entries_user_date_idx
  on public.time_entries (user_id, entry_date);

alter table public.time_entries enable row level security;

create policy "Users manage own entries"
  on public.time_entries
  for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

grant select, insert, update, delete on public.time_entries to authenticated;

create or replace view public.daily_totals
  with (security_invoker = true) as
select
  user_id,
  entry_date,
  sum(extract(epoch from (coalesce(ended_at, now()) - started_at)))::bigint
    as total_seconds
from public.time_entries
group by user_id, entry_date;

grant select on public.daily_totals to authenticated;
