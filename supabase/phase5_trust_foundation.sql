-- ============================================================================
-- Faiz-ul-Kitab ERP — Phase 5 (Part C): trust foundation
-- ============================================================================
-- HOW TO RUN: Supabase Dashboard -> SQL Editor -> paste this whole file -> Run.
--
-- RUN ORDER (fresh database):
--   1. phase1_missing_tables.sql
--   2. phase1_rls_policies.sql
--   3. phase3_parent_links.sql
--   4. fix_table_grants.sql        (harmless if already applied)
--   5. phase5_trust_foundation.sql (this file)
--
-- BEFORE RUNNING — duplicate check (Section 0 below has the queries):
--   This file adds UNIQUE indexes on students.roll_number and
--   teachers.employee_id. If duplicate values already exist, the file
--   STOPS with a clear error listing them and nothing after that point
--   is applied. Fix the duplicates in the app (edit the roll number /
--   employee ID of the extra records), then run this whole file again.
--   (پہلے ڈپلیکیٹ رول نمبر / ملازم نمبر درست کریں، پھر یہ فائل دوبارہ چلائیں۔)
--
-- WHAT THIS FILE DOES
--   1. Unique roll numbers / employee IDs (case- and space-insensitive,
--      empty values exempt) so two students/teachers can never share an
--      identity number again. The app also checks before saving and
--      shows a friendly message; this index is the backstop.
--   2. Notice targeting enforced in the database: staff (admin /
--      principal / accountant / teacher) can read every notice; a
--      parent reads only 'All' + 'Parents' notices and a student only
--      'All' + 'Students'. Before this, any logged-in user could read
--      every notice through the API and only the app hid the rest.
--   3. Teacher ownership of academic records: attendance_records,
--      student_diaries, exam_results and hifz_records gain a
--      created_by column (filled automatically with the logged-in
--      user's id on insert — the app does not send it). Afterwards:
--        - admin / principal: update & delete any row (as before,
--          plus principal may now delete attendance rows too);
--        - teacher: update & delete ONLY rows they created
--          (created_by = their login id);
--        - legacy rows created before this file have created_by NULL:
--          teachers can no longer edit/delete them (fail closed —
--          admin/principal still can). This is deliberate: nobody can
--          prove who created an old row, so it is treated as not
--          theirs. New rows are stamped automatically.
--      SELECT (who can read) and INSERT rules are unchanged.
--
-- APP COMPATIBILITY
--   The app works the same before and after this file runs: no app
--   payload sends created_by (the database default fills it), notice
--   audience values are the existing target_audience values
--   ('All' / 'Students' / 'Teachers' / 'Parents' / 'Accountant'), and
--   the app-side duplicate checks already block duplicates with a
--   friendly message. Run this file whenever convenient; until then
--   the database-level guarantees above are simply not active yet.
--
-- Safe to re-run: columns/indexes use IF NOT EXISTS, policies are
-- dropped and recreated, grants are idempotent. Running it twice gives
-- the same result. No data is deleted or rewritten by this file.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- Section 0: duplicate-detection queries (read-only, commented out)
--   Run these two first if you want to see duplicates before running the
--   whole file. They group case-/space-insensitively, exactly like the
--   unique indexes in Section 1. No rows returned = no duplicates.
-- ----------------------------------------------------------------------------
-- select lower(btrim(roll_number)) as roll_number, count(*) as records,
--        string_agg(full_name, ', ') as students
-- from public.students
-- where roll_number is not null and btrim(roll_number) <> ''
-- group by lower(btrim(roll_number))
-- having count(*) > 1
-- order by roll_number;
--
-- select lower(btrim(employee_id)) as employee_id, count(*) as records,
--        string_agg(name, ', ') as teachers
-- from public.teachers
-- where employee_id is not null and btrim(employee_id) <> ''
-- group by lower(btrim(employee_id))
-- having count(*) > 1
-- order by employee_id;


-- ----------------------------------------------------------------------------
-- Section 1: unique roll numbers and employee IDs
--   Checks for duplicates first. If any exist it raises an exception
--   naming them (nothing in this file is applied — fix the duplicates,
--   then re-run). Otherwise it creates partial unique indexes:
--   NULL / empty values are exempt (a record may legitimately have no
--   number yet), and 'FK-104', 'fk-104' and ' FK-104 ' count as the
--   same number.
-- ----------------------------------------------------------------------------
do $$
declare
  dup_students text;
  dup_teachers text;
begin
  select string_agg(
           format('%s (%s records: %s)', roll_key, cnt, names), '; ')
    into dup_students
  from (
    select lower(btrim(roll_number)) as roll_key,
           count(*) as cnt,
           string_agg(coalesce(full_name, '?'), ', ') as names
    from public.students
    where roll_number is not null and btrim(roll_number) <> ''
    group by lower(btrim(roll_number))
    having count(*) > 1
  ) d;

  select string_agg(
           format('%s (%s records: %s)', emp_key, cnt, names), '; ')
    into dup_teachers
  from (
    select lower(btrim(employee_id)) as emp_key,
           count(*) as cnt,
           string_agg(coalesce(name, '?'), ', ') as names
    from public.teachers
    where employee_id is not null and btrim(employee_id) <> ''
    group by lower(btrim(employee_id))
    having count(*) > 1
  ) d;

  if dup_students is not null or dup_teachers is not null then
    raise exception
      'Phase 5 stopped: duplicate identity numbers must be fixed first. '
      'پہلے ڈپلیکیٹ نمبر درست کریں، پھر یہ فائل دوبارہ چلائیں۔ '
      'Duplicate student roll numbers: %. '
      'Duplicate teacher employee IDs: %. '
      'Edit the extra records in the app so every roll number / employee '
      'ID is unique, then run this file again. Nothing was changed.',
      coalesce(dup_students, 'none'),
      coalesce(dup_teachers, 'none');
  end if;

  execute 'create unique index if not exists students_roll_number_unique_idx '
       || 'on public.students (lower(btrim(roll_number))) '
       || 'where roll_number is not null and btrim(roll_number) <> ''''';

  execute 'create unique index if not exists teachers_employee_id_unique_idx '
       || 'on public.teachers (lower(btrim(employee_id))) '
       || 'where employee_id is not null and btrim(employee_id) <> ''''';
end $$;


-- ----------------------------------------------------------------------------
-- Section 2: notice targeting enforced by RLS
--   notices.target_audience already exists (phase1_missing_tables.sql)
--   with values 'All' / 'Students' / 'Teachers' / 'Parents' /
--   'Accountant' from the app's notice form. The ADD COLUMN below is
--   only a safety net for a database where Phase 1 was skipped.
--   Only the SELECT policy changes; insert/update/delete stay as
--   Phase 1 defined them. Note the app additionally filters the list
--   it displays (e.g. teachers see 'All' + 'Teachers' in the UI); this
--   policy is the database-level guarantee behind it.
-- ----------------------------------------------------------------------------
alter table public.notices
  add column if not exists target_audience text not null default 'All';

alter table public.notices enable row level security;

drop policy if exists "notices_select_authenticated" on public.notices;
create policy "notices_select_authenticated"
  on public.notices for select to authenticated
  using (
    public.has_role('admin', 'principal', 'accountant', 'teacher')
    or lower(btrim(coalesce(target_audience, 'All'))) = 'all'
    or (
      public.has_role('parent')
      and lower(btrim(coalesce(target_audience, 'All')))
          in ('parents', 'parent')
    )
    or (
      public.has_role('student')
      and lower(btrim(coalesce(target_audience, 'All')))
          in ('students', 'student')
    )
  );


-- ----------------------------------------------------------------------------
-- Section 3: teacher ownership (created_by) on academic records
--   None of these four tables had a created_by / marked_by column
--   (checked against supabase/*.sql and the app models), so it is
--   added to all four. The default auth.uid() stamps new rows with
--   the creator's login id automatically; app insert payloads do not
--   send the column and need no change. No foreign key on purpose:
--   deleting a login must never block or cascade into academic
--   records. Existing rows keep created_by NULL (see header: teachers
--   cannot edit/delete those; admin/principal can).
-- ----------------------------------------------------------------------------
alter table public.attendance_records
  add column if not exists created_by uuid default auth.uid();
alter table public.attendance_records
  alter column created_by set default auth.uid();

alter table public.student_diaries
  add column if not exists created_by uuid default auth.uid();
alter table public.student_diaries
  alter column created_by set default auth.uid();

alter table public.exam_results
  add column if not exists created_by uuid default auth.uid();
alter table public.exam_results
  alter column created_by set default auth.uid();

alter table public.hifz_records
  add column if not exists created_by uuid default auth.uid();
alter table public.hifz_records
  alter column created_by set default auth.uid();

alter table public.attendance_records enable row level security;
alter table public.student_diaries    enable row level security;
alter table public.exam_results       enable row level security;
alter table public.hifz_records       enable row level security;

-- 3a. attendance_records
--     (was: update admin/principal/teacher-any-row, delete admin only)
drop policy if exists "attendance_update_staff" on public.attendance_records;
create policy "attendance_update_staff"
  on public.attendance_records for update to authenticated
  using (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and created_by = auth.uid())
  )
  with check (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and created_by = auth.uid())
  );

drop policy if exists "attendance_delete_admin" on public.attendance_records;
drop policy if exists "attendance_delete_staff_or_admin"
  on public.attendance_records;
create policy "attendance_delete_staff_or_admin"
  on public.attendance_records for delete to authenticated
  using (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and created_by = auth.uid())
  );

-- 3b. student_diaries
--     (was: update admin/principal/teacher-any-row,
--      delete admin/principal)
drop policy if exists "diaries_update_staff" on public.student_diaries;
create policy "diaries_update_staff"
  on public.student_diaries for update to authenticated
  using (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and created_by = auth.uid())
  )
  with check (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and created_by = auth.uid())
  );

drop policy if exists "diaries_delete_admin_principal"
  on public.student_diaries;
drop policy if exists "diaries_delete_staff_or_admin"
  on public.student_diaries;
create policy "diaries_delete_staff_or_admin"
  on public.student_diaries for delete to authenticated
  using (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and created_by = auth.uid())
  );

-- 3c. exam_results
--     (was: update admin/principal/teacher-any-row,
--      delete admin/principal)
drop policy if exists "results_update_staff" on public.exam_results;
create policy "results_update_staff"
  on public.exam_results for update to authenticated
  using (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and created_by = auth.uid())
  )
  with check (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and created_by = auth.uid())
  );

drop policy if exists "results_delete_admin_principal"
  on public.exam_results;
drop policy if exists "results_delete_staff_or_admin" on public.exam_results;
create policy "results_delete_staff_or_admin"
  on public.exam_results for delete to authenticated
  using (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and created_by = auth.uid())
  );

-- 3d. hifz_records
--     (was: update admin/principal/teacher-any-row,
--      delete admin/principal)
drop policy if exists "hifz_update_staff" on public.hifz_records;
create policy "hifz_update_staff"
  on public.hifz_records for update to authenticated
  using (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and created_by = auth.uid())
  )
  with check (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and created_by = auth.uid())
  );

drop policy if exists "hifz_delete_admin_principal" on public.hifz_records;
drop policy if exists "hifz_delete_staff_or_admin" on public.hifz_records;
create policy "hifz_delete_staff_or_admin"
  on public.hifz_records for delete to authenticated
  using (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and created_by = auth.uid())
  );


-- ----------------------------------------------------------------------------
-- Section 4: table-level grants for logged-in users (touched tables)
--   Same reasoning as fix_table_grants.sql: RLS decides which rows,
--   grants decide whether the table can be touched at all. Idempotent;
--   anon (not logged in) gets nothing.
-- ----------------------------------------------------------------------------
grant select, insert, update, delete on
  public.students,
  public.teachers,
  public.notices,
  public.attendance_records,
  public.student_diaries,
  public.exam_results,
  public.hifz_records
to authenticated;


-- ----------------------------------------------------------------------------
-- Section 5: verification queries (read-only, commented out)
--   Run these after the file and share the results for confirmation.
--   Expected: 2 unique indexes; notices_select_authenticated plus the
--   8 update/delete policies below; created_by on all 4 tables with
--   default auth.uid().
-- ----------------------------------------------------------------------------
-- select indexname, indexdef from pg_indexes
-- where schemaname = 'public'
--   and indexname in ('students_roll_number_unique_idx',
--                     'teachers_employee_id_unique_idx');
--
-- select tablename, policyname, cmd, qual, with_check
-- from pg_policies
-- where schemaname = 'public'
--   and policyname in (
--     'notices_select_authenticated',
--     'attendance_update_staff', 'attendance_delete_staff_or_admin',
--     'diaries_update_staff',    'diaries_delete_staff_or_admin',
--     'results_update_staff',    'results_delete_staff_or_admin',
--     'hifz_update_staff',       'hifz_delete_staff_or_admin')
-- order by tablename, cmd;
--
-- select table_name, column_name, data_type, column_default
-- from information_schema.columns
-- where table_schema = 'public' and column_name = 'created_by'
-- order by table_name;
--
-- -- How many legacy rows have no creator yet (teachers cannot edit
-- -- these; admin/principal can). Counts shrink in importance as new,
-- -- stamped rows replace old ones; nothing needs fixing by hand.
-- select 'attendance_records' as table_name, count(*) as legacy_rows
--   from public.attendance_records where created_by is null
-- union all
-- select 'student_diaries', count(*) from public.student_diaries
--   where created_by is null
-- union all
-- select 'exam_results', count(*) from public.exam_results
--   where created_by is null
-- union all
-- select 'hifz_records', count(*) from public.hifz_records
--   where created_by is null;

-- Done. Phase 5 trust foundation applied.
