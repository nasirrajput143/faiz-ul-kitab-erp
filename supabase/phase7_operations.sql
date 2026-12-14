-- ============================================================================
-- Faiz-ul-Kitab ERP — Phase 7: calendar, leave, audit log, device tokens
-- ============================================================================
-- Run this ONE file in the Supabase Dashboard SQL Editor, AFTER all
-- Phase 1/3/5/6 files (see supabase/README.md for the full order).
-- Idempotent and additive only: running it twice is safe, and it does
-- not alter or drop any existing table or data.
--
-- Creates: calendar_events, leave_applications, audit_logs
-- (append-only), device_tokens (push notifications, used only if the
-- optional Firebase setup in docs/PUSH_SETUP.md is completed).
-- Row Level Security + grants are included for every table.
--
-- After running, run supabase/phase7_verify.sql (read-only) — every
-- row should say OK.
-- ============================================================================

-- ============================================================================
-- Faiz-ul-Kitab ERP — Phase 7 part A: calendar events + leave applications
-- ============================================================================
-- Part A: calendar events + leave applications.
--
-- RUN ORDER: after phase1_rls_policies.sql (has_role helpers),
-- phase3_parent_links.sql (parent_links + is_parent_of_student) and the
-- Phase 6 files. The helpers are re-asserted below in the Phase 6b/6c
-- style, so a missing earlier helper does not break this fragment.
--
-- WHAT THIS FILE DOES
--   1. public.calendar_events — holidays / events / exams with an
--      audience (All / Students / Teachers / Parents, the notices
--      convention). The app shows a month grid, an "upcoming events"
--      dashboard card, and a holiday banner on the attendance screen.
--   2. public.leave_applications — student/teacher leave requests
--      (sick / casual / urgent / other), pending -> approved/rejected
--      by admin/principal with an optional note. Approved student
--      leave pre-selects "Leave" on the attendance roster.
--
-- ACCESS RULES (RLS, roles from public.profiles via has_role()):
--   calendar_events:
--     * select: admin/principal see all; student/teacher/parent see
--       audience 'All' plus their own audience; accountant sees 'All'.
--     * insert/update/delete: admin/principal only.
--   leave_applications:
--     * select: admin/principal see all; the applicant sees their own
--       submissions; a student/teacher sees applications about
--       themself; a parent sees applications for linked children
--       (parent_links, or the legacy students.user_id link).
--     * insert: admin/principal for anyone; teacher/student for
--       themself; parent for a linked child. New rows must start
--       'pending' and applicant_user_id must be the caller (admin/
--       principal applying on behalf are the applicant of record).
--     * update (approve/reject) and delete: admin/principal only.
--   Nobody logged out (anon) gets anything.
--
-- APP COMPATIBILITY
--   The app works before this file runs: Calendar/Leave screens show a
--   setup message naming supabase/phase7_operations.sql, the dashboard
--   upcoming-events card hides itself, and attendance keeps working
--   without the holiday banner / leave pre-select.
--
-- Safe to re-run: tables/indexes use IF NOT EXISTS, functions use
-- CREATE OR REPLACE (or are created only when missing), policies are
-- dropped and recreated, grants are idempotent. No data is deleted.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- Section 0: helper functions (Phase 1 / Phase 3 style, re-asserted)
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

-- True when the given teachers.id is the logged-in teacher's own record.
create or replace function public.is_own_teacher(p_teacher_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.teachers t
    where t.id = p_teacher_id
      and t.user_id = auth.uid()
  );
$$;

do $$
begin
  if to_regclass('public.parent_links') is not null
     and not exists (
       select 1 from pg_proc p
       join pg_namespace n on n.oid = p.pronamespace
       where n.nspname = 'public' and p.proname = 'is_parent_of_student'
     ) then
    -- parent_links exists but the Phase 3 helper is missing (partial
    -- earlier run): create the real helper, same as Phase 3.
    execute $fn$
      create function public.is_parent_of_student(p_student_id uuid)
      returns boolean language sql stable security definer
      set search_path = public
      as 'select exists (select 1 from public.parent_links pl
           where pl.student_id = p_student_id
             and pl.parent_user_id = auth.uid())';
    $fn$;
    execute $fn$
      create function public.is_parent_of_student(p_student_id text)
      returns boolean language sql stable security definer
      set search_path = public
      as 'select exists (select 1 from public.parent_links pl
           where pl.student_id::text = p_student_id
             and pl.parent_user_id = auth.uid())';
    $fn$;
  end if;

  if to_regclass('public.parent_links') is null then
    -- Phase 3 not run yet: stub returning false so the policies below
    -- still create. Running phase3_parent_links.sql later replaces
    -- these with the real parent_links check.
    if not exists (
      select 1 from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public' and p.proname = 'is_parent_of_student'
    ) then
      execute $fn$
        create function public.is_parent_of_student(p_student_id uuid)
        returns boolean language sql stable security definer
        set search_path = public
        as 'select false';
      $fn$;
      execute $fn$
        create function public.is_parent_of_student(p_student_id text)
        returns boolean language sql stable security definer
        set search_path = public
        as 'select false';
      $fn$;
    end if;
  end if;
end $$;


-- ----------------------------------------------------------------------------
-- Section 1: calendar_events
--   created_by is a plain uuid (the creator's auth id), no FK — same
--   convention as parent_links.parent_user_id / students.user_id.
-- ----------------------------------------------------------------------------
create table if not exists public.calendar_events (
  id          uuid primary key default gen_random_uuid(),
  title       text not null,
  description text,
  event_type  text not null default 'event'
              check (event_type in ('holiday', 'event', 'exam')),
  start_date  date not null,
  end_date    date not null,
  audience    text not null default 'All'
              check (audience in ('All', 'Students', 'Teachers', 'Parents')),
  created_by  uuid,
  created_at  timestamptz not null default now(),
  check (end_date >= start_date)
);

create index if not exists calendar_events_start_date_idx
  on public.calendar_events (start_date);
create index if not exists calendar_events_range_idx
  on public.calendar_events (start_date, end_date);


-- ----------------------------------------------------------------------------
-- Section 2: leave_applications
--   Exactly one of student_id / teacher_id is set, matching person_type.
--   applicant_user_id / decided_by are plain uuids (auth ids), no FK.
--   Deleting a student/teacher record removes their applications
--   (ON DELETE CASCADE, like parent_links).
-- ----------------------------------------------------------------------------
create table if not exists public.leave_applications (
  id                uuid primary key default gen_random_uuid(),
  person_type       text not null
                    check (person_type in ('student', 'teacher')),
  student_id        uuid references public.students (id) on delete cascade,
  teacher_id        uuid references public.teachers (id) on delete cascade,
  applicant_user_id uuid,
  leave_type        text not null default 'other'
                    check (leave_type in ('sick', 'casual', 'urgent', 'other')),
  start_date        date not null,
  end_date          date not null,
  reason            text not null default '',
  status            text not null default 'pending'
                    check (status in ('pending', 'approved', 'rejected')),
  approver_note     text,
  decided_by        uuid,
  decided_at        timestamptz,
  created_at        timestamptz not null default now(),
  check (end_date >= start_date),
  check (
    (person_type = 'student' and student_id is not null and teacher_id is null)
    or
    (person_type = 'teacher' and teacher_id is not null and student_id is null)
  )
);

create index if not exists leave_applications_student_idx
  on public.leave_applications (student_id);
create index if not exists leave_applications_teacher_idx
  on public.leave_applications (teacher_id);
create index if not exists leave_applications_applicant_idx
  on public.leave_applications (applicant_user_id);
create index if not exists leave_applications_status_idx
  on public.leave_applications (status);
create index if not exists leave_applications_range_idx
  on public.leave_applications (start_date, end_date);


-- ----------------------------------------------------------------------------
-- Section 3: Row Level Security + grants
-- ----------------------------------------------------------------------------
alter table public.calendar_events    enable row level security;
alter table public.leave_applications enable row level security;

-- calendar_events: read by audience/role, manage admin/principal.
drop policy if exists "calendar_events_select_by_audience"
  on public.calendar_events;
create policy "calendar_events_select_by_audience"
  on public.calendar_events for select to authenticated
  using (
    public.has_role('admin', 'principal')
    or audience = 'All'
    or (audience = 'Students' and public.has_role('student'))
    or (audience = 'Teachers' and public.has_role('teacher'))
    or (audience = 'Parents' and public.has_role('parent'))
  );

drop policy if exists "calendar_events_insert_admin_principal"
  on public.calendar_events;
create policy "calendar_events_insert_admin_principal"
  on public.calendar_events for insert to authenticated
  with check (
    public.has_role('admin', 'principal')
    and (created_by is null or created_by = auth.uid())
  );

drop policy if exists "calendar_events_update_admin_principal"
  on public.calendar_events;
create policy "calendar_events_update_admin_principal"
  on public.calendar_events for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "calendar_events_delete_admin_principal"
  on public.calendar_events;
create policy "calendar_events_delete_admin_principal"
  on public.calendar_events for delete to authenticated
  using (public.has_role('admin', 'principal'));

-- leave_applications: admin/principal full; applicant own; the person
-- themself; parent for linked children. Decide (update) is
-- admin/principal only, so an applicant cannot approve their own leave.
drop policy if exists "leave_applications_select_own_or_manager"
  on public.leave_applications;
create policy "leave_applications_select_own_or_manager"
  on public.leave_applications for select to authenticated
  using (
    public.has_role('admin', 'principal')
    or applicant_user_id = auth.uid()
    or (
      student_id is not null
      and (
        public.is_linked_student(student_id::text)
        or public.is_parent_of_student(student_id)
      )
    )
    or (
      teacher_id is not null
      and public.is_own_teacher(teacher_id)
    )
  );

drop policy if exists "leave_applications_insert_own_or_manager"
  on public.leave_applications;
create policy "leave_applications_insert_own_or_manager"
  on public.leave_applications for insert to authenticated
  with check (
    status = 'pending'
    and (
      (
        public.has_role('admin', 'principal')
        and (applicant_user_id is null or applicant_user_id = auth.uid())
      )
      or (
        applicant_user_id = auth.uid()
        and (
          (
            person_type = 'student'
            and student_id is not null
            and teacher_id is null
            and (
              public.is_linked_student(student_id::text)
              or public.is_parent_of_student(student_id)
            )
          )
          or (
            person_type = 'teacher'
            and teacher_id is not null
            and student_id is null
            and public.is_own_teacher(teacher_id)
          )
        )
      )
    )
  );

drop policy if exists "leave_applications_update_admin_principal"
  on public.leave_applications;
create policy "leave_applications_update_admin_principal"
  on public.leave_applications for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "leave_applications_delete_admin_principal"
  on public.leave_applications;
create policy "leave_applications_delete_admin_principal"
  on public.leave_applications for delete to authenticated
  using (public.has_role('admin', 'principal'));

-- Table-level grants (RLS still restricts rows by role; anon gets
-- nothing).
grant select, insert, update, delete on
  public.calendar_events,
  public.leave_applications
to authenticated;


-- ----------------------------------------------------------------------------
-- Verification (read-only; uncomment to run after the above):
--   select 'calendar_events' as table_name, count(*) from public.calendar_events
--   union all
--   select 'leave_applications', count(*) from public.leave_applications;
--   select policyname, cmd from pg_policies
--   where schemaname = 'public'
--     and tablename in ('calendar_events', 'leave_applications')
--   order by tablename, policyname;
-- Expected: both tables exist (0 rows is fine) and 8 policies listed
-- (4 per table).
-- ----------------------------------------------------------------------------

-- ============================================================================
-- Faiz-ul-Kitab ERP — Phase 7 (part C+F): audit log + push device tokens
-- ============================================================================
-- HOW TO RUN: Supabase Dashboard -> SQL Editor -> paste -> Run.
-- (The coordinator assembles the phase7_parts/*.sql fragments into one
-- Phase 7 file; this fragment is also safe to run on its own.)
--
-- RUN ORDER: after phase1_rls_policies.sql (profiles + role helpers).
-- Phase 6 files are NOT required for this part.
--
-- WHAT THIS FILE DOES
--   1. audit_logs: one row per important action (login, settings
--      change, account creation, fee collect/reverse, bulk vouchers,
--      donation, payroll finalize/pay, exam publish/unpublish,
--      promotion, student/teacher changes, imports). The app writes
--      these fire-and-forget; before this file runs the inserts fail
--      silently and nothing else is affected.
--   2. device_tokens: one row per phone/browser FCM token, used by
--      the send-push Edge Function template
--      (supabase/functions/send-push/). Push itself stays OFF until
--      Firebase is connected per docs/PUSH_SETUP.md and the app is
--      rebuilt with --dart-define=PUSH_ENABLED=true; this table is
--      harmless until then.
--
-- ACCESS RULES (RLS, roles from public.profiles via has_role()):
--   * audit_logs INSERT: any signed-in user, but ONLY with
--     actor_id = auth.uid() — nobody can forge another user's entry.
--   * audit_logs SELECT: admin / principal only.
--   * audit_logs UPDATE/DELETE: no policies at all — the log is
--     append-only from the app. (A database owner can still prune
--     very old rows manually in the SQL Editor if it ever grows.)
--   * device_tokens: each user fully manages their OWN rows;
--     admin / principal may SELECT all (so they can see which
--     devices are registered). The Edge Function reads tokens with
--     the service-role key, which bypasses RLS.
--   * Nobody logged out (anon) gets anything.
--
-- Safe to re-run: tables/indexes use IF NOT EXISTS, policies are
-- dropped and recreated, grants are idempotent. No data is deleted.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- Section 0: helper functions (identical to Phase 1 / 6b / 6c;
-- CREATE OR REPLACE is safe and keeps this fragment self-contained)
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


-- ----------------------------------------------------------------------------
-- Section 1: audit_logs
--   actor_email / actor_role are snapshots taken at write time, so the
--   log stays readable even if the account is later renamed/removed.
--   entity_id is text because entities are a mix of uuids and
--   roll numbers / month labels.
-- ----------------------------------------------------------------------------
create table if not exists public.audit_logs (
  id          uuid primary key default gen_random_uuid(),
  actor_id    uuid not null,
  actor_email text,
  actor_role  text,
  action      text not null,
  entity      text not null,
  entity_id   text,
  summary     text,
  created_at  timestamptz not null default now()
);

create index if not exists audit_logs_created_at_idx
  on public.audit_logs (created_at desc);
create index if not exists audit_logs_action_created_idx
  on public.audit_logs (action, created_at desc);
create index if not exists audit_logs_actor_created_idx
  on public.audit_logs (actor_id, created_at desc);


-- ----------------------------------------------------------------------------
-- Section 2: device_tokens
--   token is unique: if the same phone signs in as a different user,
--   the app upserts on token and the row moves to the new user.
-- ----------------------------------------------------------------------------
create table if not exists public.device_tokens (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null,
  token      text not null unique,
  platform   text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists device_tokens_user_idx
  on public.device_tokens (user_id);


-- ----------------------------------------------------------------------------
-- Section 3: Row Level Security + grants
-- ----------------------------------------------------------------------------
alter table public.audit_logs    enable row level security;
alter table public.device_tokens enable row level security;

-- audit_logs: insert own only; read admin/principal; no update/delete.
drop policy if exists "audit_logs_insert_own_actor"
  on public.audit_logs;
create policy "audit_logs_insert_own_actor"
  on public.audit_logs for insert to authenticated
  with check (actor_id = auth.uid());

drop policy if exists "audit_logs_select_admin_principal"
  on public.audit_logs;
create policy "audit_logs_select_admin_principal"
  on public.audit_logs for select to authenticated
  using (public.has_role('admin', 'principal'));

-- device_tokens: own rows full access; admin/principal may read all.
drop policy if exists "device_tokens_select_own_or_admin"
  on public.device_tokens;
create policy "device_tokens_select_own_or_admin"
  on public.device_tokens for select to authenticated
  using (
    user_id = auth.uid()
    or public.has_role('admin', 'principal')
  );

drop policy if exists "device_tokens_insert_own"
  on public.device_tokens;
create policy "device_tokens_insert_own"
  on public.device_tokens for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists "device_tokens_update_own"
  on public.device_tokens;
create policy "device_tokens_update_own"
  on public.device_tokens for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists "device_tokens_delete_own"
  on public.device_tokens;
create policy "device_tokens_delete_own"
  on public.device_tokens for delete to authenticated
  using (user_id = auth.uid());

-- Grants (RLS above does the real fencing; without these grants
-- PostgREST returns 42501 even when a policy would allow the row —
-- the Phase 6 grant lesson). audit_logs deliberately gets NO
-- update/delete grant, matching the missing policies.
grant select, insert on public.audit_logs to authenticated;
grant select, insert, update, delete on public.device_tokens
  to authenticated;


-- ----------------------------------------------------------------------------
-- Section 4: verification queries (read-only, commented out)
--   Expected: both tables listed; audit_logs has 2 policies,
--   device_tokens has 4.
-- ----------------------------------------------------------------------------
-- select table_name from information_schema.tables
-- where table_schema = 'public'
--   and table_name in ('audit_logs', 'device_tokens')
-- order by table_name;
--
-- select tablename, count(*) as policies
-- from pg_policies
-- where schemaname = 'public'
--   and tablename in ('audit_logs', 'device_tokens')
-- group by tablename
-- order by tablename;
