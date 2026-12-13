-- ============================================================================
-- Faiz-ul-Kitab ERP — Phase 1: create the 4 missing tables
-- ============================================================================
-- HOW TO RUN: Supabase Dashboard -> SQL Editor -> paste this whole file -> Run.
-- Run this file FIRST, then supabase/phase1_rls_policies.sql.
--
-- Why: the app code already reads/writes these tables (diary, exam results,
-- notices, timetable) but they do not exist in the database yet, so those
-- modules could never save real data. Column names match the Dart models'
-- toJson()/fromJson() keys exactly.
--
-- Safe to re-run: every statement uses IF NOT EXISTS.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1) student_diaries — daily diary entries per student
--    (lib/features/academic_diary/data/models/student_diary_model.dart)
-- ----------------------------------------------------------------------------
create table if not exists public.student_diaries (
  id              uuid primary key default gen_random_uuid(),
  student_id      uuid references public.students (id) on delete cascade,
  student_name    text not null default '',
  roll_number     text not null default '',
  department      text not null default '',
  subject         text not null default '',
  teacher_name    text not null default '',
  date            date not null default current_date,
  classwork       text not null default '',
  homework        text not null default '',
  teacher_remarks text,
  instructions    text,
  is_completed    boolean not null default false,
  created_at      timestamptz not null default now()
);

create index if not exists student_diaries_roll_number_idx
  on public.student_diaries (roll_number);
create index if not exists student_diaries_department_idx
  on public.student_diaries (department);
create index if not exists student_diaries_date_idx
  on public.student_diaries (date desc);

-- ----------------------------------------------------------------------------
-- 2) exam_results — subject-wise exam marks per student
--    (lib/features/academic_results/data/models/exam_result_model.dart)
-- ----------------------------------------------------------------------------
create table if not exists public.exam_results (
  id              uuid primary key default gen_random_uuid(),
  student_id      uuid references public.students (id) on delete cascade,
  student_name    text not null default '',
  roll_number     text not null default '',
  exam_title      text not null default '',
  department      text not null default '',
  subject         text not null default '',
  total_marks     numeric not null default 100,
  obtained_marks  numeric not null default 0,
  percentage      numeric not null default 0,
  grade           text not null default '',
  teacher_remarks text not null default '',
  exam_date       date not null default current_date,
  created_at      timestamptz not null default now()
);

create index if not exists exam_results_roll_number_idx
  on public.exam_results (roll_number);
create index if not exists exam_results_department_idx
  on public.exam_results (department);
create index if not exists exam_results_exam_date_idx
  on public.exam_results (exam_date desc);

-- ----------------------------------------------------------------------------
-- 3) notices — announcements for students / teachers / parents / all
--    (lib/features/notices/data/models/notice_model.dart)
-- ----------------------------------------------------------------------------
create table if not exists public.notices (
  id                uuid primary key default gen_random_uuid(),
  title             text not null default '',
  content           text not null default '',
  category          text not null default 'General',
  priority          text not null default 'Normal',
  target_audience   text not null default 'All',
  target_department text,
  author_name       text not null default 'Administrator',
  is_read           boolean not null default false,
  created_at        timestamptz not null default now()
);

create index if not exists notices_created_at_idx
  on public.notices (created_at desc);

-- ----------------------------------------------------------------------------
-- 4) timetable_entries — period schedule per department/class
--    (lib/features/timetable/data/models/timetable_model.dart)
--    start_time/end_time are text because the app stores display strings
--    such as '08:00 AM'.
-- ----------------------------------------------------------------------------
create table if not exists public.timetable_entries (
  id           uuid primary key default gen_random_uuid(),
  department   text not null default '',
  day_of_week  text not null default 'Monday',
  period_name  text not null default '',
  start_time   text not null default '08:00 AM',
  end_time     text not null default '09:00 AM',
  subject      text not null default '',
  teacher_name text not null default '',
  room_number  text not null default '',
  created_at   timestamptz not null default now()
);

create index if not exists timetable_entries_department_idx
  on public.timetable_entries (department);
create index if not exists timetable_entries_teacher_name_idx
  on public.timetable_entries (teacher_name);

-- ----------------------------------------------------------------------------
-- Row Level Security: switch it ON for the new tables now.
-- The actual access rules (policies) are created by the next file:
--   supabase/phase1_rls_policies.sql
-- Until that file runs, these tables are locked to everyone except the
-- Supabase dashboard / service role. That is intentional and safe.
-- ----------------------------------------------------------------------------
alter table public.student_diaries   enable row level security;
alter table public.exam_results      enable row level security;
alter table public.notices           enable row level security;
alter table public.timetable_entries enable row level security;

-- Table-level privileges for logged-in users. RLS policies (next file)
-- decide WHICH rows each role may touch, but Postgres checks these grants
-- first: without them every query is refused with error 42501
-- ("permission denied for table ...") before RLS is even consulted.
-- No grant to anon: not-logged-in users get nothing.
grant select, insert, update, delete on
  public.student_diaries,
  public.exam_results,
  public.notices,
  public.timetable_entries
to authenticated;

-- Done. Next: run supabase/phase1_rls_policies.sql
