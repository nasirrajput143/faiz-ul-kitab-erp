-- ============================================================================
-- Faiz-ul-Kitab ERP — schema snapshot of the EXISTING 8 tables
-- ============================================================================
-- DOCUMENTATION ONLY. Do NOT run this on the live database.
--
-- These tables already exist in the user's Supabase project (verified
-- 2026-12-13 by querying pg_class/pg_attribute; all 8 have RLS enabled).
-- This file records their shape in Git so the schema is never lost and a
-- fresh project could be recreated. Column names are exact (from the live
-- database); column TYPES are inferred from the app's Dart models and may
-- differ in detail from the live tables.
--
-- The 4 tables added in Phase 1 are in phase1_missing_tables.sql.
-- Access rules for all 12 tables are in phase1_rls_policies.sql.
-- ============================================================================

-- Login roles, one row per Supabase Auth user. id = auth.users.id.
create table if not exists public.profiles (
  id         uuid primary key,              -- references auth.users (id)
  full_name  text,
  email      text,
  role       text,                          -- admin/principal/accountant/teacher/parent/student
  created_at timestamptz default now()
);

create table if not exists public.students (
  id                  uuid primary key default gen_random_uuid(),
  roll_number         text,
  full_name           text,
  father_name         text,
  grade_or_department text,
  is_hifz_student     boolean default false,
  guardian_phone      text,
  admission_date      date,
  is_active           boolean default true,
  user_id             uuid                  -- linked login (student/parent), nullable
);

create table if not exists public.teachers (
  id            uuid primary key default gen_random_uuid(),
  name          text,
  employee_id   text,
  designation   text,
  department    text,
  phone         text,
  qualification text,
  joining_date  date,
  status        text default 'Active',
  user_id       uuid                        -- linked login (teacher), nullable
);

create table if not exists public.attendance_records (
  id                      uuid primary key default gen_random_uuid(),
  person_id               uuid,             -- students.id or teachers.id
  name                    text,
  roll_or_employee_number text,
  type                    text,             -- 'student' or 'staff'
  date                    date,
  status                  text,             -- present/absent/late/leave
  department_or_grade     text
);

create table if not exists public.fee_vouchers (
  id           uuid primary key default gen_random_uuid(),
  student_id   uuid,
  student_name text,
  roll_number  text,
  month        text,
  total_amount numeric,
  paid_amount  numeric,
  status       text,
  due_date     date,
  payment_date date
);

create table if not exists public.financial_transactions (
  id               uuid primary key default gen_random_uuid(),
  title            text,
  category         text,
  amount           numeric,
  type             text,                    -- income/expense
  date             date,
  reference_number text
);

create table if not exists public.hifz_records (
  id           uuid primary key default gen_random_uuid(),
  student_id   uuid,
  student_name text,
  roll_number  text,
  current_para integer,
  sabaq        text,
  sabqi        text,
  manzil       text,
  grade        text,
  record_date  date
);

create table if not exists public.institution_settings (
  id                  uuid primary key default gen_random_uuid(),
  institution_name    text,
  address             text,
  contact_phone       text,
  email               text,
  academic_year       text,
  is_dark_mode        boolean default false,
  language            text,
  auto_backup_enabled boolean default false
);
