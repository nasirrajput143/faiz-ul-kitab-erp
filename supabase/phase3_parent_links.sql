-- ============================================================================
-- Faiz-ul-Kitab ERP — Phase 3: parent multi-child links + Hifz remarks
-- ============================================================================
-- HOW TO RUN: Supabase Dashboard -> SQL Editor -> paste this whole file -> Run.
--
-- RUN ORDER: after BOTH Phase 1 files
--   1. supabase/phase1_missing_tables.sql
--   2. supabase/phase1_rls_policies.sql   (creates current_user_role /
--      has_role / is_linked_student and the 48 policies this file extends)
--   3. supabase/phase3_parent_links.sql   (this file)
-- Phase 2 (admin creates user accounts) needed no SQL.
--
-- WHY THIS FILE EXISTS
--   Until now a parent login could see only ONE child: the student record
--   whose students.user_id equals the parent's login id. That single slot
--   is shared with the student login, so linking a parent replaced the
--   student's link (and vice versa), and siblings could not be linked to
--   one parent account at all.
--
-- WHAT THIS FILE DOES
--   1. Creates public.parent_links: one row per (parent login, child).
--      A parent can now be linked to many children, and a child can be
--      linked to more than one parent login (e.g. father and mother),
--      without touching students.user_id (the student's own login link
--      keeps working exactly as before).
--   2. Adds a helper is_parent_of_student(...) in the same style as the
--      Phase 1 helpers.
--   3. Recreates ONLY the six SELECT policies listed in Section 4,
--      preserving every existing staff/linked rule exactly and ADDING
--      "or the caller is a parent linked via parent_links". No INSERT /
--      UPDATE / DELETE policy is changed: parents stay read-only.
--   4. Adds hifz_records.teacher_remarks (text) so the Ustad remarks the
--      app already collects are finally stored instead of discarded.
--   5. Ends with read-only verification queries (Section 6).
--
-- WHAT IT DOES NOT DO
--   * It does not delete or change any existing data. Existing parents
--     linked through students.user_id keep working (the app falls back
--     to that link when a parent has no parent_links rows, and the old
--     RLS rule `user_id = auth.uid()` / is_linked_student(...) is kept).
--   * An OPTIONAL one-time backfill that copies existing parent links
--     from students.user_id into parent_links is included, commented
--     out, in Section 5. Run it only if you want to.
--
-- Safe to re-run: table/indexes/column use IF NOT EXISTS, functions use
-- CREATE OR REPLACE, policies are dropped and recreated. Running this
-- file twice gives the same result and never duplicates links
-- (unique(parent_user_id, student_id)).
--
-- BEFORE RUNNING — same safety check as Phase 1 (read-only):
--     select id, full_name, email, role from public.profiles;
--   Confirm your own login is there with role 'admin'. This file does
--   not change profiles access, so lock-out risk is low, but the check
--   costs nothing.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- Section 1: parent_links table
--   parent_user_id = the parent's Supabase Auth id (= profiles.id).
--   It deliberately has NO foreign key: profiles.id already mirrors
--   auth.users.id, and keeping this column a plain uuid matches how
--   students.user_id / teachers.user_id are stored in this project.
--   student_id DOES reference students(id): deleting a student record
--   automatically removes its parent links (ON DELETE CASCADE), so a
--   link can never point at a child that no longer exists.
--   relation is free text for the admin's note ('Father', 'Mother',
--   'Guardian', ...); the app may leave it null.
-- ----------------------------------------------------------------------------
create table if not exists public.parent_links (
  id             uuid primary key default gen_random_uuid(),
  parent_user_id uuid not null,
  student_id     uuid not null references public.students (id) on delete cascade,
  relation       text,
  created_at     timestamptz default now(),
  unique (parent_user_id, student_id)
);

-- Lookups the app and the RLS helper actually make:
--   "children of this parent"  -> parent_user_id
--   "parents of this student"  -> student_id
create index if not exists parent_links_parent_user_id_idx
  on public.parent_links (parent_user_id);
create index if not exists parent_links_student_id_idx
  on public.parent_links (student_id);

alter table public.parent_links enable row level security;

-- Table-level privileges for logged-in users. Row Level Security below
-- still decides WHICH rows each role may touch; without these grants
-- Postgres would refuse every query before RLS is even consulted
-- (error 42501, "permission denied for table ...").
-- (No grant to anon: not-logged-in users get nothing, as in Phase 1.)
-- All 13 app tables are granted here, not just parent_links, so running
-- the files in order on a fresh database — or re-running this file on an
-- older one — always leaves the grants complete. Idempotent.
-- See also supabase/fix_table_grants.sql (the same grants on their own).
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


-- ----------------------------------------------------------------------------
-- Section 2: helper function is_parent_of_student(...)
--   True when the logged-in user has a parent_links row for the given
--   student. Same style as the Phase 1 helpers: SECURITY DEFINER (the
--   function itself bypasses RLS on parent_links, avoiding recursion
--   when parent_links policies and other tables' policies call it),
--   STABLE, and a pinned search_path.
--
--   Two overloads:
--     * (uuid) — the canonical form, for uuid columns.
--     * (text) — mirrors Phase 1's is_linked_student(text); the six
--       policies in Section 4 pass student_id::text / person_id::text
--       exactly as Phase 1 does, so they keep working whether those
--       columns are uuid or text in the live tables.
-- ----------------------------------------------------------------------------
create or replace function public.is_parent_of_student(p_student_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.parent_links pl
    where pl.student_id = p_student_id
      and pl.parent_user_id = auth.uid()
  );
$$;

create or replace function public.is_parent_of_student(p_student_id text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.parent_links pl
    where pl.student_id::text = p_student_id
      and pl.parent_user_id = auth.uid()
  );
$$;


-- ----------------------------------------------------------------------------
-- Section 3: policies on parent_links itself
--   * admin / principal: full manage (create, change, remove links) —
--     the app's Settings -> User Accounts screen runs as admin.
--   * staff (admin/principal/teacher/accountant, the same staff set
--     Phase 1 uses for reading students): may SELECT links.
--   * a parent may SELECT only their own links
--     (parent_user_id = auth.uid()) — this is what the parent portal
--     reads to find its children. Parents cannot insert/update/delete
--     links: only the office decides who is linked to whom.
--   * student / anon: no access.
-- ----------------------------------------------------------------------------
drop policy if exists "parent_links_select_own_or_staff" on public.parent_links;
create policy "parent_links_select_own_or_staff"
  on public.parent_links for select to authenticated
  using (
    parent_user_id = auth.uid()
    or public.has_role('admin', 'principal', 'teacher', 'accountant')
  );

drop policy if exists "parent_links_insert_admin_principal" on public.parent_links;
create policy "parent_links_insert_admin_principal"
  on public.parent_links for insert to authenticated
  with check (public.has_role('admin', 'principal'));

drop policy if exists "parent_links_update_admin_principal" on public.parent_links;
create policy "parent_links_update_admin_principal"
  on public.parent_links for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "parent_links_delete_admin_principal" on public.parent_links;
create policy "parent_links_delete_admin_principal"
  on public.parent_links for delete to authenticated
  using (public.has_role('admin', 'principal'));


-- ----------------------------------------------------------------------------
-- Section 4: extend the six SELECT policies with parent_links access
--   Each policy below is the Phase 1 policy verbatim PLUS one added
--   line:  or public.is_parent_of_student(<student id>::text)
--   Staff access and the old students.user_id link access are preserved
--   exactly; nothing that was visible becomes hidden, and parents gain
--   read access only to their linked children's rows.
--   Ids are cast to text, mirroring Phase 1, so the rule works whether
--   the id columns are uuid or text.
-- ----------------------------------------------------------------------------

-- 4a) students: staff read all; student/parent read own linked row;
--     NOW ALSO: a parent reads every child linked in parent_links.
drop policy if exists "students_select_staff_or_linked" on public.students;
create policy "students_select_staff_or_linked"
  on public.students for select to authenticated
  using (
    public.has_role('admin', 'principal', 'accountant', 'teacher')
    or user_id = auth.uid()
    or public.is_parent_of_student(id::text)
  );

-- 4b) fee_vouchers: finance staff read all; linked student/parent read
--     own vouchers; NOW ALSO: parent of a linked child reads theirs.
--     (Teachers still see no fees; the transaction ledger is untouched.)
drop policy if exists "fee_vouchers_select_finance_or_linked" on public.fee_vouchers;
create policy "fee_vouchers_select_finance_or_linked"
  on public.fee_vouchers for select to authenticated
  using (
    public.has_role('admin', 'principal', 'accountant')
    or public.is_linked_student(student_id::text)
    or public.is_parent_of_student(student_id::text)
  );

-- 4c) attendance_records: staff read all; linked student/parent read
--     own rows; NOW ALSO: parent of a linked child reads theirs.
--
--     Linkage note: attendance has no student_id column. Phase 1 links
--     a row to a student through person_id (the students.id, stored
--     alongside name / roll_or_employee_number / type for display),
--     and this policy extends that same person_id path — it is the
--     reliable identifier. We deliberately do NOT also match on
--     roll_or_employee_number: roll numbers can repeat across classes
--     or years, so a roll-number match could show one child's
--     attendance to another child's parent. A legacy attendance row
--     whose person_id is empty simply stays invisible to parents
--     (staff still see it) — failing closed is the safe direction.
drop policy if exists "attendance_select_staff_or_linked" on public.attendance_records;
create policy "attendance_select_staff_or_linked"
  on public.attendance_records for select to authenticated
  using (
    public.has_role('admin', 'principal', 'accountant', 'teacher')
    or public.is_linked_student(person_id::text)
    or public.is_parent_of_student(person_id::text)
  );

-- 4d) exam_results: admin/principal/teacher read all; linked
--     student/parent read own; NOW ALSO: parent of a linked child.
drop policy if exists "results_select_staff_or_linked" on public.exam_results;
create policy "results_select_staff_or_linked"
  on public.exam_results for select to authenticated
  using (
    public.has_role('admin', 'principal', 'teacher')
    or public.is_linked_student(student_id::text)
    or public.is_parent_of_student(student_id::text)
  );

-- 4e) hifz_records: admin/principal/teacher read all; linked
--     student/parent read own; NOW ALSO: parent of a linked child.
drop policy if exists "hifz_select_staff_or_linked" on public.hifz_records;
create policy "hifz_select_staff_or_linked"
  on public.hifz_records for select to authenticated
  using (
    public.has_role('admin', 'principal', 'teacher')
    or public.is_linked_student(student_id::text)
    or public.is_parent_of_student(student_id::text)
  );

-- 4f) student_diaries: admin/principal/teacher read all; linked
--     student/parent read own; NOW ALSO: parent of a linked child.
drop policy if exists "diaries_select_staff_or_linked" on public.student_diaries;
create policy "diaries_select_staff_or_linked"
  on public.student_diaries for select to authenticated
  using (
    public.has_role('admin', 'principal', 'teacher')
    or public.is_linked_student(student_id::text)
    or public.is_parent_of_student(student_id::text)
  );


-- ----------------------------------------------------------------------------
-- Section 5: Hifz teacher remarks column + OPTIONAL backfill
-- ----------------------------------------------------------------------------

-- The app has always collected Ustad remarks on the Hifz form, but the
-- live table had no column for them, so they were silently discarded.
-- Nullable text: old rows simply have no remarks.
alter table public.hifz_records
  add column if not exists teacher_remarks text;

-- OPTIONAL backfill — NOT run automatically. If some parents are
-- already linked the old way (students.user_id = a parent login), this
-- copies those links into parent_links so they also appear in
-- Settings -> User Accounts and can gain siblings. It changes nothing
-- else: students.user_id is left as-is, and ON CONFLICT DO NOTHING
-- makes it safe to run more than once. To use it, remove the leading
-- "-- " from the 7 lines below and run them once.
--
-- insert into public.parent_links (parent_user_id, student_id)
-- select s.user_id, s.id
-- from public.students s
-- join public.profiles p on p.id = s.user_id
-- where s.user_id is not null
--   and lower(trim(p.role)) = 'parent'
-- on conflict (parent_user_id, student_id) do nothing;


-- ----------------------------------------------------------------------------
-- Section 6: verification (read-only — safe to run any time)
--   These three queries run as part of this file. Expected results:
--     1. parent_links_table = 'public.parent_links' (not null)
--     2. 10 policy rows: 4 on parent_links + the 6 updated SELECT
--        policies, all cmd = 'SELECT' except the parent_links
--        INSERT/UPDATE/DELETE rows
--     3. one row: teacher_remarks | text
--   Send the results back for confirmation.
-- ----------------------------------------------------------------------------
select to_regclass('public.parent_links') as parent_links_table;

select tablename, policyname, cmd, roles
from pg_policies
where schemaname = 'public'
  and (
    tablename = 'parent_links'
    or policyname in (
      'students_select_staff_or_linked',
      'fee_vouchers_select_finance_or_linked',
      'attendance_select_staff_or_linked',
      'results_select_staff_or_linked',
      'hifz_select_staff_or_linked',
      'diaries_select_staff_or_linked'
    )
  )
order by tablename, policyname;

select column_name, data_type
from information_schema.columns
where table_schema = 'public'
  and table_name = 'hifz_records'
  and column_name = 'teacher_remarks';
