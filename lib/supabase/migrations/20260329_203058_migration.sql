-- Savage Rehab for Concussion
-- Migration: create initial tables first, then apply RLS + policies.
-- Fixes: "Cannot apply RLS policies before tables exist"

-- Enable UUID generation
create extension if not exists "pgcrypto";

-- =========================
-- Tables
-- =========================

create table if not exists public.user_profiles (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  aerobic_minutes integer not null default 10,
  balance_hold_seconds integer not null default 30,
  audio_cues_enabled boolean not null default true
);

create table if not exists public.symptom_logs (
  id uuid primary key default gen_random_uuid(),
  date date not null,
  score integer not null default 0,
  symptoms text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint symptom_logs_score_range check (score >= 0 and score <= 10)
);

create table if not exists public.daily_plan_progress (
  id uuid primary key default gen_random_uuid(),
  date date not null,
  completed_exercise_ids text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists idx_symptom_logs_date_unique on public.symptom_logs (date);
create unique index if not exists idx_daily_plan_progress_date_unique on public.daily_plan_progress (date);

-- =========================
-- RLS + policies
-- =========================

alter table public.user_profiles enable row level security;
alter table public.symptom_logs enable row level security;
alter table public.daily_plan_progress enable row level security;

-- NOTE: MVP policies allow anon + authenticated access.
-- For production, link rows to auth.users and restrict per-user.

-- user_profiles
drop policy if exists "user_profiles_select" on public.user_profiles;
drop policy if exists "user_profiles_insert" on public.user_profiles;
drop policy if exists "user_profiles_update" on public.user_profiles;
drop policy if exists "user_profiles_delete" on public.user_profiles;

create policy "user_profiles_select" on public.user_profiles for select to anon, authenticated using (true);
create policy "user_profiles_insert" on public.user_profiles for insert to anon, authenticated with check (true);
create policy "user_profiles_update" on public.user_profiles for update to anon, authenticated using (true) with check (true);
create policy "user_profiles_delete" on public.user_profiles for delete to anon, authenticated using (true);

-- symptom_logs
drop policy if exists "symptom_logs_select" on public.symptom_logs;
drop policy if exists "symptom_logs_insert" on public.symptom_logs;
drop policy if exists "symptom_logs_update" on public.symptom_logs;
drop policy if exists "symptom_logs_delete" on public.symptom_logs;

create policy "symptom_logs_select" on public.symptom_logs for select to anon, authenticated using (true);
create policy "symptom_logs_insert" on public.symptom_logs for insert to anon, authenticated with check (true);
create policy "symptom_logs_update" on public.symptom_logs for update to anon, authenticated using (true) with check (true);
create policy "symptom_logs_delete" on public.symptom_logs for delete to anon, authenticated using (true);

-- daily_plan_progress
drop policy if exists "daily_plan_progress_select" on public.daily_plan_progress;
drop policy if exists "daily_plan_progress_insert" on public.daily_plan_progress;
drop policy if exists "daily_plan_progress_update" on public.daily_plan_progress;
drop policy if exists "daily_plan_progress_delete" on public.daily_plan_progress;

create policy "daily_plan_progress_select" on public.daily_plan_progress for select to anon, authenticated using (true);
create policy "daily_plan_progress_insert" on public.daily_plan_progress for insert to anon, authenticated with check (true);
create policy "daily_plan_progress_update" on public.daily_plan_progress for update to anon, authenticated using (true) with check (true);
create policy "daily_plan_progress_delete" on public.daily_plan_progress for delete to anon, authenticated using (true);
