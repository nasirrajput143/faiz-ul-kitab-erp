-- ============================================================================
-- Faiz-ul-Kitab ERP — Fix: table-level GRANTs for logged-in users
-- ============================================================================
-- HOW TO RUN: Supabase Dashboard -> SQL Editor -> paste this whole file -> Run.
-- Run AFTER supabase/phase3_parent_links.sql (it grants on parent_links too,
-- so that table must exist first). Safe to re-run: granting a privilege that
-- is already granted changes nothing (idempotent).
--
-- WHY THIS FILE EXISTS
--   Row Level Security policies (phase1_rls_policies.sql and
--   phase3_parent_links.sql) decide WHICH ROWS each role may touch — but
--   Postgres checks table-level privileges first. Without a GRANT, every
--   query from a logged-in user is refused before RLS is even consulted,
--   with error 42501: "permission denied for table attendance_records".
--   That is exactly what the installed app showed on the dashboard: login
--   worked (auth + profiles), then the first data query was denied.
--   The original 8 tables were created outside these SQL files and never
--   received grants for the `authenticated` role; the Phase 1/3 files now
--   include the grants too, so a fresh setup works in one pass — this file
--   repairs databases that were set up before that.
--
-- WHAT IT DOES
--   Grants select/insert/update/delete on all 13 app tables to
--   `authenticated` (any logged-in user). This does NOT widen who sees
--   what: the RLS policies still restrict every row by role
--   (admin / principal / accountant / teacher / parent / student).
--   `anon` (not logged in) deliberately gets nothing.
-- ============================================================================

grant select, insert, update, delete on
  public.profiles,
  public.students,
  public.teachers,
  public.attendance_records,
  public.fee_vouchers,
  public.financial_transactions,
  public.hifz_records,
  public.institution_settings,
  public.student_diaries,
  public.exam_results,
  public.notices,
  public.timetable_entries,
  public.parent_links
to authenticated;

-- Done. Reopen the app / tap Retry on the dashboard — data should load.
