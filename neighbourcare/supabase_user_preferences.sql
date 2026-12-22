-- NeighbourCare: Per-user personalized settings across all app sections.
-- Run this in your Supabase SQL Editor.

create table if not exists public.user_preferences (
  user_id uuid primary key references auth.users(id) on delete cascade,
  global jsonb not null default '{}'::jsonb,
  groceries jsonb not null default '{}'::jsonb,
  weather jsonb not null default '{}'::jsonb,
  traffic jsonb not null default '{}'::jsonb,
  dining jsonb not null default '{}'::jsonb,
  jobs jsonb not null default '{}'::jsonb,
  housing jsonb not null default '{}'::jsonb,
  community jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

alter table public.user_preferences enable row level security;

drop policy if exists "Users can read own preferences" on public.user_preferences;
create policy "Users can read own preferences"
  on public.user_preferences
  for select
  using (auth.uid() = user_id);

drop policy if exists "Users can insert own preferences" on public.user_preferences;
create policy "Users can insert own preferences"
  on public.user_preferences
  for insert
  with check (auth.uid() = user_id);

drop policy if exists "Users can update own preferences" on public.user_preferences;
create policy "Users can update own preferences"
  on public.user_preferences
  for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users can delete own preferences" on public.user_preferences;
create policy "Users can delete own preferences"
  on public.user_preferences
  for delete
  using (auth.uid() = user_id);
