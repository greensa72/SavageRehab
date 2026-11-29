-- Savage Rehab for Concussion
-- Initial RLS policies
-- NOTE: Some migration runners require tables to exist before policies run.
-- If you hit "Cannot apply RLS policies before tables exist", apply the ordered
-- migration at: lib/supabase/migrations/20260329_203058_migration.sql
-- NOTE: This initial MVP allows both anon and authenticated access.
-- For production, you typically link rows to auth.users and restrict access per-user.

alter table public.user_profiles enable row level security;
alter table public.symptom_logs enable row level security;
alter table public.daily_plan_progress enable row level security;

-- user_profiles
drop policy if exists "user_profiles_select" on public.user_profiles;
drop policy if exists "user_profiles_insert" on public.user_profiles;
drop policy if exists "user_profiles_update" on public.user_profiles;
drop policy if exists "user_profiles_delete" on public.user_profiles;

create policy "user_profiles_select" on public.user_profiles
for select to anon, authenticated
using (true);

create policy "user_profiles_insert" on public.user_profiles
for insert to anon, authenticated
with check (true);

create policy "user_profiles_update" on public.user_profiles
for update to anon, authenticated
using (true)
with check (true);

create policy "user_profiles_delete" on public.user_profiles
for delete to anon, authenticated
using (true);

-- symptom_logs
drop policy if exists "symptom_logs_select" on public.symptom_logs;
drop policy if exists "symptom_logs_insert" on public.symptom_logs;
drop policy if exists "symptom_logs_update" on public.symptom_logs;
drop policy if exists "symptom_logs_delete" on public.symptom_logs;

create policy "symptom_logs_select" on public.symptom_logs
for select to anon, authenticated
using (true);

create policy "symptom_logs_insert" on public.symptom_logs
for insert to anon, authenticated
with check (true);

create policy "symptom_logs_update" on public.symptom_logs
for update to anon, authenticated
using (true)
with check (true);

create policy "symptom_logs_delete" on public.symptom_logs
for delete to anon, authenticated
using (true);

-- daily_plan_progress
drop policy if exists "daily_plan_progress_select" on public.daily_plan_progress;
drop policy if exists "daily_plan_progress_insert" on public.daily_plan_progress;
drop policy if exists "daily_plan_progress_update" on public.daily_plan_progress;
drop policy if exists "daily_plan_progress_delete" on public.daily_plan_progress;

create policy "daily_plan_progress_select" on public.daily_plan_progress
for select to anon, authenticated
using (true);

create policy "daily_plan_progress_insert" on public.daily_plan_progress
for insert to anon, authenticated
with check (true);

create policy "daily_plan_progress_update" on public.daily_plan_progress
for update to anon, authenticated
using (true)
with check (true);

create policy "daily_plan_progress_delete" on public.daily_plan_progress
for delete to anon, authenticated
using (true);
