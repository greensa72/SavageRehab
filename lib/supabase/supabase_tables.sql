-- Savage Rehab for Concussion
-- Initial Supabase schema (local-first models mirrored to Postgres)
-- NOTE: If your migration runner applies policies before tables, use the ordered
-- migration at: lib/supabase/migrations/20260329_203058_migration.sql

-- Enable UUID generation
create extension if not exists "pgcrypto";

-- Stores user personalization settings (currently not linked to auth.users).
create table if not exists public.user_profiles (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  aerobic_minutes integer not null default 10,
  balance_hold_seconds integer not null default 30,
  audio_cues_enabled boolean not null default true
);

-- Stores daily symptom check-ins.
create table if not exists public.symptom_logs (
  id uuid primary key default gen_random_uuid(),
  date date not null,
  score integer not null default 0,
  symptoms text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint symptom_logs_score_range check (score >= 0 and score <= 10)
);

-- Stores lightweight progress for the daily plan (completed exercise ids).
create table if not exists public.daily_plan_progress (
  id uuid primary key default gen_random_uuid(),
  date date not null,
  completed_exercise_ids text[] not null default '{}',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Basic uniqueness: one row per day (can be relaxed later).
create unique index if not exists idx_symptom_logs_date_unique on public.symptom_logs (date);
create unique index if not exists idx_daily_plan_progress_date_unique on public.daily_plan_progress (date);
