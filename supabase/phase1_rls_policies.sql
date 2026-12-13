-- ============================================================================
-- Faiz-ul-Kitab ERP — Phase 1: Row Level Security (RLS) policies
-- ============================================================================
-- HOW TO RUN: Supabase Dashboard -> SQL Editor -> paste this whole file -> Run.
-- Run AFTER supabase/phase1_missing_tables.sql.
--
-- BEFORE RUNNING — one safety check (very important):
--   The app decides each user's role from the public.profiles table.
--   First run this read-only query and confirm your own account exists
--   with role 'admin':
--
--     select id, full_name, email, role from public.profiles;
--
--   If there is NO row for your login, or its role is not 'admin', do NOT
--   run this file yet — you could lock yourself out of the app data.
--   In that case, first create/fix your admin profile with the snippet at
--   the bottom of this file (Section 9), then run this file.
--
-- WHAT THIS FILE DOES
--   * Replaces ALL existing policies on the 12 app tables with the rules
--     below (old permissive policies would otherwise silently override
--     these rules, because Postgres OR-combines policies).
--   * Roles come from public.profiles.role:
--       admin, principal, accountant, teacher, parent, student
--   * admin      -> full access to everything.
--   * principal  -> full access except deleting financial records/profiles.
--   * accountant -> finance read/write, read students/teachers/attendance.
--   * teacher    -> read students/teachers; write attendance, diary,
--                   exam results, timetable, notices; read hifz/fees? No:
--                   fees and financial records are NOT visible to teachers.
--   * parent     -> read-only, only rows linked to their child account
--                   (students.user_id = their login id). Full parent-child
--                   linking for multiple children comes in a later phase.
--   * student    -> read-only, only their own linked rows.
--   * Anyone not logged in (anon key only) -> no access at all.
--
-- Safe to re-run: policies are dropped and recreated, functions use
-- CREATE OR REPLACE. Running it twice gives the same result.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- Section 1: helper functions
--   current_user_role() reads the caller's role from public.profiles.
--   SECURITY DEFINER means the function itself bypasses RLS on profiles,
--   which avoids infinite recursion when policies on profiles use it.
-- ----------------------------------------------------------------------------
create or replace function public.current_user_role()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select lower(trim(role)) from public.profiles where id = auth.uid();
$$;

create or replace function public.has_role(variadic roles text[])
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(public.current_user_role() = any (roles), false);
$$;

-- True when the given students.id belongs to the logged-in user
-- (student seeing own data, or parent linked through students.user_id).
create or replace function public.is_linked_student(p_student_id text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.students s
    where s.id::text = p_student_id
      and s.user_id = auth.uid()
  );
$$;


-- ----------------------------------------------------------------------------
-- Section 2: remove ALL existing policies on the app tables
--   (so the rules below are the only rules — see header note).
-- ----------------------------------------------------------------------------
do $$
declare
  pol record;
begin
  for pol in
    select schemaname, tablename, policyname
    from pg_policies
    where schemaname = 'public'
      and tablename in (
        'profiles', 'students', 'teachers', 'attendance_records',
        'fee_vouchers', 'financial_transactions', 'hifz_records',
        'institution_settings', 'student_diaries', 'exam_results',
        'notices', 'timetable_entries'
      )
  loop
    execute format('drop policy if exists %I on %I.%I',
                   pol.policyname, pol.schemaname, pol.tablename);
  end loop;
end $$;

-- Make sure RLS is switched on everywhere (idempotent).
alter table public.profiles               enable row level security;
alter table public.students               enable row level security;
alter table public.teachers               enable row level security;
alter table public.attendance_records     enable row level security;
alter table public.fee_vouchers           enable row level security;
alter table public.financial_transactions enable row level security;
alter table public.hifz_records           enable row level security;
alter table public.institution_settings   enable row level security;
alter table public.student_diaries        enable row level security;
alter table public.exam_results           enable row level security;
alter table public.notices                enable row level security;
alter table public.timetable_entries      enable row level security;


-- ----------------------------------------------------------------------------
-- Section 3: profiles — who can see/manage login roles
--   Everyone can read their OWN profile (the app needs this at login).
--   Only admin can create/change/delete profiles.
-- ----------------------------------------------------------------------------
create policy "profiles_select_own_or_admin"
  on public.profiles for select to authenticated
  using (id = auth.uid() or public.has_role('admin', 'principal'));

create policy "profiles_insert_admin"
  on public.profiles for insert to authenticated
  with check (public.has_role('admin'));

create policy "profiles_update_admin"
  on public.profiles for update to authenticated
  using (public.has_role('admin'))
  with check (public.has_role('admin'));

create policy "profiles_delete_admin"
  on public.profiles for delete to authenticated
  using (public.has_role('admin'));


-- ----------------------------------------------------------------------------
-- Section 4: students & teachers (core records)
--   Staff (admin/principal/accountant/teacher) can read the lists.
--   Student/parent can read only their linked student row.
--   Only admin/principal can add, edit or delete these records.
-- ----------------------------------------------------------------------------
create policy "students_select_staff_or_linked"
  on public.students for select to authenticated
  using (
    public.has_role('admin', 'principal', 'accountant', 'teacher')
    or user_id = auth.uid()
  );

create policy "students_insert_admin_principal"
  on public.students for insert to authenticated
  with check (public.has_role('admin', 'principal'));

create policy "students_update_admin_principal"
  on public.students for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

create policy "students_delete_admin"
  on public.students for delete to authenticated
  using (public.has_role('admin'));

create policy "teachers_select_staff_or_own"
  on public.teachers for select to authenticated
  using (
    public.has_role('admin', 'principal', 'accountant', 'teacher')
    or user_id = auth.uid()
  );

create policy "teachers_insert_admin_principal"
  on public.teachers for insert to authenticated
  with check (public.has_role('admin', 'principal'));

create policy "teachers_update_admin_principal"
  on public.teachers for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

create policy "teachers_delete_admin"
  on public.teachers for delete to authenticated
  using (public.has_role('admin'));


-- ----------------------------------------------------------------------------
-- Section 5: attendance, diary, exam results, hifz (academic records)
--   Staff read; teachers (and admin/principal) write.
--   Student/parent read only their linked student's rows.
--   person_id / student_id are compared as text so the rule works whether
--   those columns are uuid or text in the existing tables.
-- ----------------------------------------------------------------------------
create policy "attendance_select_staff_or_linked"
  on public.attendance_records for select to authenticated
  using (
    public.has_role('admin', 'principal', 'accountant', 'teacher')
    or public.is_linked_student(person_id::text)
  );

create policy "attendance_insert_staff"
  on public.attendance_records for insert to authenticated
  with check (public.has_role('admin', 'principal', 'teacher'));

create policy "attendance_update_staff"
  on public.attendance_records for update to authenticated
  using (public.has_role('admin', 'principal', 'teacher'))
  with check (public.has_role('admin', 'principal', 'teacher'));

create policy "attendance_delete_admin"
  on public.attendance_records for delete to authenticated
  using (public.has_role('admin'));

create policy "diaries_select_staff_or_linked"
  on public.student_diaries for select to authenticated
  using (
    public.has_role('admin', 'principal', 'teacher')
    or public.is_linked_student(student_id::text)
  );

create policy "diaries_insert_staff"
  on public.student_diaries for insert to authenticated
  with check (public.has_role('admin', 'principal', 'teacher'));

create policy "diaries_update_staff"
  on public.student_diaries for update to authenticated
  using (public.has_role('admin', 'principal', 'teacher'))
  with check (public.has_role('admin', 'principal', 'teacher'));

create policy "diaries_delete_admin_principal"
  on public.student_diaries for delete to authenticated
  using (public.has_role('admin', 'principal'));

create policy "results_select_staff_or_linked"
  on public.exam_results for select to authenticated
  using (
    public.has_role('admin', 'principal', 'teacher')
    or public.is_linked_student(student_id::text)
  );

create policy "results_insert_staff"
  on public.exam_results for insert to authenticated
  with check (public.has_role('admin', 'principal', 'teacher'));

create policy "results_update_staff"
  on public.exam_results for update to authenticated
  using (public.has_role('admin', 'principal', 'teacher'))
  with check (public.has_role('admin', 'principal', 'teacher'));

create policy "results_delete_admin_principal"
  on public.exam_results for delete to authenticated
  using (public.has_role('admin', 'principal'));

create policy "hifz_select_staff_or_linked"
  on public.hifz_records for select to authenticated
  using (
    public.has_role('admin', 'principal', 'teacher')
    or public.is_linked_student(student_id::text)
  );

create policy "hifz_insert_staff"
  on public.hifz_records for insert to authenticated
  with check (public.has_role('admin', 'principal', 'teacher'));

create policy "hifz_update_staff"
  on public.hifz_records for update to authenticated
  using (public.has_role('admin', 'principal', 'teacher'))
  with check (public.has_role('admin', 'principal', 'teacher'));

create policy "hifz_delete_admin_principal"
  on public.hifz_records for delete to authenticated
  using (public.has_role('admin', 'principal'));


-- ----------------------------------------------------------------------------
-- Section 6: finance (fee vouchers & transactions)
--   Only admin/principal/accountant. Parents/students may read their own
--   fee vouchers, but never the institution's transaction ledger.
-- ----------------------------------------------------------------------------
create policy "fee_vouchers_select_finance_or_linked"
  on public.fee_vouchers for select to authenticated
  using (
    public.has_role('admin', 'principal', 'accountant')
    or public.is_linked_student(student_id::text)
  );

create policy "fee_vouchers_insert_finance"
  on public.fee_vouchers for insert to authenticated
  with check (public.has_role('admin', 'principal', 'accountant'));

create policy "fee_vouchers_update_finance"
  on public.fee_vouchers for update to authenticated
  using (public.has_role('admin', 'principal', 'accountant'))
  with check (public.has_role('admin', 'principal', 'accountant'));

create policy "fee_vouchers_delete_admin"
  on public.fee_vouchers for delete to authenticated
  using (public.has_role('admin'));

create policy "transactions_select_finance"
  on public.financial_transactions for select to authenticated
  using (public.has_role('admin', 'principal', 'accountant'));

create policy "transactions_insert_finance"
  on public.financial_transactions for insert to authenticated
  with check (public.has_role('admin', 'principal', 'accountant'));

create policy "transactions_update_finance"
  on public.financial_transactions for update to authenticated
  using (public.has_role('admin', 'principal', 'accountant'))
  with check (public.has_role('admin', 'principal', 'accountant'));

create policy "transactions_delete_admin"
  on public.financial_transactions for delete to authenticated
  using (public.has_role('admin'));


-- ----------------------------------------------------------------------------
-- Section 7: notices, timetable, institution settings
--   Any logged-in user can read these (the app filters notices by audience).
--   Writing is limited to admin/principal/teacher (settings: admin/principal).
-- ----------------------------------------------------------------------------
create policy "notices_select_authenticated"
  on public.notices for select to authenticated
  using (true);

create policy "notices_insert_staff"
  on public.notices for insert to authenticated
  with check (public.has_role('admin', 'principal', 'teacher'));

create policy "notices_update_staff"
  on public.notices for update to authenticated
  using (public.has_role('admin', 'principal', 'teacher'))
  with check (public.has_role('admin', 'principal', 'teacher'));

create policy "notices_delete_admin_principal"
  on public.notices for delete to authenticated
  using (public.has_role('admin', 'principal'));

create policy "timetable_select_authenticated"
  on public.timetable_entries for select to authenticated
  using (true);

create policy "timetable_insert_staff"
  on public.timetable_entries for insert to authenticated
  with check (public.has_role('admin', 'principal', 'teacher'));

create policy "timetable_update_staff"
  on public.timetable_entries for update to authenticated
  using (public.has_role('admin', 'principal', 'teacher'))
  with check (public.has_role('admin', 'principal', 'teacher'));

create policy "timetable_delete_admin_principal"
  on public.timetable_entries for delete to authenticated
  using (public.has_role('admin', 'principal'));

create policy "settings_select_authenticated"
  on public.institution_settings for select to authenticated
  using (true);

create policy "settings_insert_admin_principal"
  on public.institution_settings for insert to authenticated
  with check (public.has_role('admin', 'principal'));

create policy "settings_update_admin_principal"
  on public.institution_settings for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

create policy "settings_delete_admin"
  on public.institution_settings for delete to authenticated
  using (public.has_role('admin'));


-- ----------------------------------------------------------------------------
-- Section 7b: table-level privileges for logged-in users
--   The policies above decide WHICH rows each role may touch, but Postgres
--   checks table-level grants first: without them every query is refused
--   with error 42501 ("permission denied for table ...") before RLS is
--   even consulted. (That is what the installed app showed on the
--   dashboard when these grants were missing.) Granting to `authenticated`
--   does not widen access — RLS still restricts every row by role.
--   No grant to anon: not-logged-in users get nothing.
--   Idempotent: safe to re-run. See also supabase/fix_table_grants.sql,
--   which repairs databases set up before these grants were added here.
-- ----------------------------------------------------------------------------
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
  public.timetable_entries
to authenticated;


-- ----------------------------------------------------------------------------
-- Section 8: verification (read-only — safe to run any time)
--   After running this file, this query lists the active rules.
--   Send the result back for confirmation.
-- ----------------------------------------------------------------------------
-- select tablename, policyname, cmd, roles
-- from pg_policies
-- where schemaname = 'public'
-- order by tablename, policyname;


-- ----------------------------------------------------------------------------
-- Section 9: ONLY IF NEEDED — create/fix your own admin profile
--   Use this only if the check at the top shows no 'admin' profile for
--   your login. Replace the email with your login email, remove the
--   leading "-- " from the 5 lines below, and run them BEFORE this file.
--   (It copies your id/email from Supabase Auth automatically.)
-- ----------------------------------------------------------------------------
-- insert into public.profiles (id, full_name, email, role)
-- select id, coalesce(raw_user_meta_data ->> 'full_name', email), email, 'admin'
-- from auth.users
-- where email = 'YOUR-LOGIN-EMAIL@example.com'
-- on conflict (id) do update set role = 'admin';
