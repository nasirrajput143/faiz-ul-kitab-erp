-- ============================================================================
-- Faiz-ul-Kitab ERP — Phase 6c: exams depth + Hifz depth
-- ============================================================================
-- HOW TO RUN: Supabase Dashboard -> SQL Editor -> paste this whole file -> Run.
--
-- RUN ORDER (fresh database):
--   1. phase1_missing_tables.sql
--   2. phase1_rls_policies.sql
--   3. phase3_parent_links.sql
--   4. fix_table_grants.sql          (harmless if already applied)
--   5. phase5_trust_foundation.sql
--   6. phase6a_structure.sql
--   7. phase6b_finance.sql
--   8. phase6c_exams_hifz.sql        (this file)
--
-- WHAT THIS FILE DOES
--   1. Real exams: `exams` (name / term / academic year / dates /
--      is_published), `exam_subjects` (which subjects, for which
--      class, total + pass marks) and `exam_marks` (one row per
--      student per exam subject; absent flag + remarks). The old
--      flat `exam_results` rows keep working exactly as before —
--      nothing is migrated or deleted.
--   2. `institution_settings.grading_scale` (jsonb, nullable): the
--      ONE configurable grading scale used everywhere in the app.
--      Null = app default A+ >=90, A >=80, B >=70, C >=60, D >=50,
--      F <50. Admin/principal edit it in Exams -> Grading Scale.
--   3. Structured Hifz columns on `hifz_records` (sabaq surah/ayah
--      range, sabqi/manzil para numbers, ghalti count, per-component
--      grades, target para/date, record type daily/para_test, nazra
--      level/para/page). The existing free-text sabaq/sabqi/manzil
--      fields are untouched.
--   4. Hifz completion on `students`: hifz_completed_at +
--      hifz_sanad_number (set when an admin/principal marks a
--      student as a completed Hafiz; the sanad certificate prints
--      from these).
--
-- ACCESS RULES (RLS, roles from public.profiles via has_role()):
--   * admin / principal : manage exams, exam subjects, marks
--     (including publish/unpublish and delete).
--   * teacher           : read exams/subjects, enter + edit marks.
--   * accountant        : read-only (exams, subjects, marks).
--   * parent / student  : read ONLY marks of PUBLISHED exams for
--     their own linked student (students.user_id link, or
--     parent_links via is_parent_of_student from Phase 3), plus the
--     published exam/subject rows those marks belong to. Unpublished
--     exams are invisible to them at the database level.
--   * Nobody logged out (anon) gets anything.
--
-- ROBUSTNESS
--   * If phase6a_structure.sql has not run yet, public.classes /
--     public.subjects do not exist: class_id / subject_id columns
--     are still created, just without the foreign keys (run 6a
--     first if you can; re-running this file after 6a adds the
--     missing FKs). Exam subjects then key off the class_name /
--     subject_name text fallbacks, exactly like the app does.
--   * If Phase 1 / Phase 3 helpers are missing, minimal versions
--     are created so this file does not fail halfway
--     (is_parent_of_student then returns false until
--     phase3_parent_links.sql runs).
--
-- APP COMPATIBILITY
--   The app works before this file runs: legacy exam_results pages,
--   report cards, Hifz entry (structured fields are dropped with an
--   Urdu notice naming this file) and ID cards / certificates keep
--   working; the new Exams screens show an Urdu setup message
--   naming this file instead of crashing.
--
-- Safe to re-run: tables/columns/indexes use IF NOT EXISTS, policies
-- are dropped and recreated, grants are idempotent. No data is
-- deleted.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- Section 0: helper functions (only created when missing)
--   Same pattern as phase6b: Phase 1 pair recreated identically;
--   Phase 3 pair created only when absent.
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

do $$
begin
  if to_regclass('public.parent_links') is not null
     and not exists (
       select 1 from pg_proc p
       join pg_namespace n on n.oid = p.pronamespace
       where n.nspname = 'public' and p.proname = 'is_parent_of_student'
     ) then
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
-- Section 1: exams + exam subjects + exam marks
--   class_id / subject_id start WITHOUT foreign keys; Section 4 adds
--   them when Phase 6a's classes/subjects tables exist.
-- ----------------------------------------------------------------------------
create table if not exists public.exams (
  id            uuid primary key default gen_random_uuid(),
  name          text not null,
  term          text,
  academic_year text,
  start_date    date,
  end_date      date,
  is_published  boolean not null default false,
  created_by    uuid default auth.uid(),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create table if not exists public.exam_subjects (
  id           uuid primary key default gen_random_uuid(),
  exam_id      uuid not null references public.exams (id)
                 on delete cascade,
  class_id     uuid,
  class_name   text,
  subject_id   uuid,
  subject_name text not null,
  total_marks  numeric not null default 100 check (total_marks > 0),
  pass_marks   numeric not null default 33 check (pass_marks >= 0),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

-- One row per exam + class + subject (case-/space-insensitive on the
-- text names, matching how the app keys classes before Phase 6a).
create unique index if not exists exam_subjects_exam_class_subject_idx
  on public.exam_subjects (
    exam_id,
    coalesce(lower(btrim(class_name)), ''),
    lower(btrim(subject_name)));

create index if not exists exam_subjects_exam_id_idx
  on public.exam_subjects (exam_id);

create table if not exists public.exam_marks (
  id              uuid primary key default gen_random_uuid(),
  exam_id         uuid not null references public.exams (id)
                    on delete cascade,
  exam_subject_id uuid not null references public.exam_subjects (id)
                    on delete cascade,
  student_id      uuid references public.students (id)
                    on delete set null,
  student_name    text,
  roll_number     text not null,
  obtained_marks  numeric check (obtained_marks is null
                                 or obtained_marks >= 0),
  is_absent       boolean not null default false,
  remarks         text,
  entered_by      uuid default auth.uid(),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

-- Marks entry upserts on this key: re-saving a grid updates rows in
-- place instead of duplicating them.
create unique index if not exists exam_marks_subject_roll_idx
  on public.exam_marks (exam_subject_id, lower(btrim(roll_number)));

create index if not exists exam_marks_exam_id_idx
  on public.exam_marks (exam_id);
create index if not exists exam_marks_student_id_idx
  on public.exam_marks (student_id);
create index if not exists exam_marks_roll_idx
  on public.exam_marks (lower(btrim(roll_number)));


-- ----------------------------------------------------------------------------
-- Section 2: configurable grading scale (null = app default)
-- ----------------------------------------------------------------------------
alter table public.institution_settings
  add column if not exists grading_scale jsonb;


-- ----------------------------------------------------------------------------
-- Section 3: structured Hifz columns + completion/sanad on students
--   All additive and nullable (record_type defaults to 'daily' so
--   existing rows read as daily records).
-- ----------------------------------------------------------------------------
alter table public.hifz_records
  add column if not exists sabaq_surah     text,
  add column if not exists sabaq_ayah_from integer,
  add column if not exists sabaq_ayah_to   integer,
  add column if not exists sabqi_para      integer,
  add column if not exists manzil_para     integer,
  add column if not exists ghalti_count    integer,
  add column if not exists sabaq_grade     text,
  add column if not exists sabqi_grade     text,
  add column if not exists manzil_grade    text,
  add column if not exists target_para     integer,
  add column if not exists target_date     date,
  add column if not exists record_type     text not null default 'daily',
  add column if not exists nazra_level     text,
  add column if not exists nazra_para      integer,
  add column if not exists nazra_page      integer;

-- record_type / nazra_level vocabularies, added only when absent so
-- re-runs stay clean. NOT VALID is avoided on purpose: existing rows
-- all carry the 'daily' default, so validation passes immediately.
do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'hifz_records_record_type_check'
      and conrelid = 'public.hifz_records'::regclass
  ) then
    alter table public.hifz_records
      add constraint hifz_records_record_type_check
      check (record_type in ('daily', 'para_test'));
  end if;

  if not exists (
    select 1 from pg_constraint
    where conname = 'hifz_records_nazra_level_check'
      and conrelid = 'public.hifz_records'::regclass
  ) then
    alter table public.hifz_records
      add constraint hifz_records_nazra_level_check
      check (nazra_level is null
             or nazra_level in ('qaida', 'nazra', 'tajweed'));
  end if;
end $$;

alter table public.students
  add column if not exists hifz_completed_at   timestamptz,
  add column if not exists hifz_sanad_number   text;


-- ----------------------------------------------------------------------------
-- Section 4: class_id / subject_id foreign keys, only when Phase 6a's
-- classes/subjects tables exist (see ROBUSTNESS in the header).
-- Re-running this file after 6a adds any FK that was skipped.
-- ----------------------------------------------------------------------------
do $$
begin
  if to_regclass('public.classes') is not null then
    if not exists (
      select 1 from pg_constraint
      where conname = 'exam_subjects_class_id_fkey'
        and conrelid = 'public.exam_subjects'::regclass
    ) then
      alter table public.exam_subjects
        add constraint exam_subjects_class_id_fkey
        foreign key (class_id) references public.classes (id)
        on delete set null;
    end if;
  end if;

  if to_regclass('public.subjects') is not null then
    if not exists (
      select 1 from pg_constraint
      where conname = 'exam_subjects_subject_id_fkey'
        and conrelid = 'public.exam_subjects'::regclass
    ) then
      alter table public.exam_subjects
        add constraint exam_subjects_subject_id_fkey
        foreign key (subject_id) references public.subjects (id)
        on delete set null;
    end if;
  end if;
end $$;


-- ----------------------------------------------------------------------------
-- Section 5: Row Level Security
--   Staff (admin/principal/teacher/accountant) read everything;
--   admin/principal manage exams + subjects; teacher also writes
--   marks; parent/student read only their linked student's marks in
--   PUBLISHED exams (and the published exam/subject rows).
-- ----------------------------------------------------------------------------
alter table public.exams         enable row level security;
alter table public.exam_subjects enable row level security;
alter table public.exam_marks    enable row level security;

-- exams -------------------------------------------------------------------
drop policy if exists "exams_select_staff_or_published" on public.exams;
create policy "exams_select_staff_or_published"
  on public.exams for select to authenticated
  using (
    public.has_role('admin', 'principal', 'teacher', 'accountant')
    or (
      is_published
      and public.has_role('parent', 'student')
    )
  );

drop policy if exists "exams_insert_admin_principal" on public.exams;
create policy "exams_insert_admin_principal"
  on public.exams for insert to authenticated
  with check (public.has_role('admin', 'principal'));

drop policy if exists "exams_update_admin_principal" on public.exams;
create policy "exams_update_admin_principal"
  on public.exams for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "exams_delete_admin_principal" on public.exams;
create policy "exams_delete_admin_principal"
  on public.exams for delete to authenticated
  using (public.has_role('admin', 'principal'));

-- exam_subjects ------------------------------------------------------------
drop policy if exists "exam_subjects_select_staff_or_published"
  on public.exam_subjects;
create policy "exam_subjects_select_staff_or_published"
  on public.exam_subjects for select to authenticated
  using (
    public.has_role('admin', 'principal', 'teacher', 'accountant')
    or (
      public.has_role('parent', 'student')
      and exists (
        select 1 from public.exams e
        where e.id = exam_subjects.exam_id and e.is_published
      )
    )
  );

drop policy if exists "exam_subjects_insert_admin_principal"
  on public.exam_subjects;
create policy "exam_subjects_insert_admin_principal"
  on public.exam_subjects for insert to authenticated
  with check (public.has_role('admin', 'principal'));

drop policy if exists "exam_subjects_update_admin_principal"
  on public.exam_subjects;
create policy "exam_subjects_update_admin_principal"
  on public.exam_subjects for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "exam_subjects_delete_admin_principal"
  on public.exam_subjects;
create policy "exam_subjects_delete_admin_principal"
  on public.exam_subjects for delete to authenticated
  using (public.has_role('admin', 'principal'));

-- exam_marks ----------------------------------------------------------------
-- Parent/student: published exam AND the mark belongs to their linked
-- student. The link check uses student_id when present and falls back
-- to matching the linked student's roll number (marks entered before
-- a student row was linked still carry the roll).
drop policy if exists "exam_marks_select_staff_or_linked_published"
  on public.exam_marks;
create policy "exam_marks_select_staff_or_linked_published"
  on public.exam_marks for select to authenticated
  using (
    public.has_role('admin', 'principal', 'teacher', 'accountant')
    or (
      public.has_role('parent', 'student')
      and exists (
        select 1 from public.exams e
        where e.id = exam_marks.exam_id and e.is_published
      )
      and (
        (exam_marks.student_id is not null
         and (
           public.is_linked_student(exam_marks.student_id::text)
           or public.is_parent_of_student(exam_marks.student_id)
         ))
        or exists (
          select 1 from public.students s
          where lower(btrim(s.roll_number))
                  = lower(btrim(exam_marks.roll_number))
            and (
              s.user_id = auth.uid()
              or public.is_parent_of_student(s.id)
            )
        )
      )
    )
  );

drop policy if exists "exam_marks_insert_staff" on public.exam_marks;
create policy "exam_marks_insert_staff"
  on public.exam_marks for insert to authenticated
  with check (public.has_role('admin', 'principal', 'teacher'));

drop policy if exists "exam_marks_update_staff" on public.exam_marks;
create policy "exam_marks_update_staff"
  on public.exam_marks for update to authenticated
  using (public.has_role('admin', 'principal', 'teacher'))
  with check (public.has_role('admin', 'principal', 'teacher'));

drop policy if exists "exam_marks_delete_admin_principal"
  on public.exam_marks;
create policy "exam_marks_delete_admin_principal"
  on public.exam_marks for delete to authenticated
  using (public.has_role('admin', 'principal'));


-- ----------------------------------------------------------------------------
-- Section 6: table-level grants (RLS above still restricts every row;
-- anon gets nothing). Same lesson as fix_table_grants.sql.
-- ----------------------------------------------------------------------------
grant select, insert, update, delete on
  public.exams,
  public.exam_subjects,
  public.exam_marks
to authenticated;


-- ============================================================================
-- Verification (read-only; run after the file above and share results)
-- ----------------------------------------------------------------------------
-- 1. New tables exist:
-- select table_name from information_schema.tables
--  where table_schema = 'public'
--    and table_name in ('exams', 'exam_subjects', 'exam_marks')
--  order by table_name;
--
-- 2. Policies on the new tables (expect 4 + 4 + 4 = 12):
-- select tablename, policyname, cmd from pg_policies
--  where schemaname = 'public'
--    and tablename in ('exams', 'exam_subjects', 'exam_marks')
--  order by tablename, cmd, policyname;
--
-- 3. New columns (grading_scale, Hifz structured, completion):
-- select table_name, column_name, data_type
--   from information_schema.columns
--  where table_schema = 'public'
--    and (
--      (table_name = 'institution_settings'
--        and column_name = 'grading_scale')
--      or (table_name = 'students'
--        and column_name in ('hifz_completed_at', 'hifz_sanad_number'))
--      or (table_name = 'hifz_records'
--        and column_name in ('sabaq_surah', 'sabaq_ayah_from',
--          'sabaq_ayah_to', 'sabqi_para', 'manzil_para',
--          'ghalti_count', 'sabaq_grade', 'sabqi_grade',
--          'manzil_grade', 'target_para', 'target_date',
--          'record_type', 'nazra_level', 'nazra_para', 'nazra_page'))
--    )
--  order by table_name, column_name;
--
-- 4. Unique keys for subjects/marks upserts:
-- select indexname from pg_indexes
--  where schemaname = 'public'
--    and indexname in ('exam_subjects_exam_class_subject_idx',
--                      'exam_marks_subject_roll_idx');
--
-- 5. Nothing published yet / counts:
-- select (select count(*) from public.exams) as exams,
--        (select count(*) from public.exams where is_published)
--          as published_exams,
--        (select count(*) from public.exam_subjects) as exam_subjects,
--        (select count(*) from public.exam_marks) as exam_marks;
-- ============================================================================
