-- ============================================================================
-- Faiz-ul-Kitab ERP — Phase 6a: structure (classes/sections/subjects/years)
--                              + richer profiles & photos
-- ============================================================================
-- HOW TO RUN: Supabase Dashboard -> SQL Editor -> paste this whole file -> Run.
--
-- RUN ORDER (fresh database):
--   1. phase1_missing_tables.sql
--   2. phase1_rls_policies.sql
--   3. phase3_parent_links.sql
--   4. fix_table_grants.sql          (harmless if already applied)
--   5. phase5_trust_foundation.sql
--   6. phase6a_structure.sql         (this file)
--
-- WHAT THIS FILE DOES
--   1. Structure tables: academic_years, classes, sections, subjects and
--      subject_assignments (which teacher teaches which subject to which
--      class/section). students gains class_id + section_id links.
--   2. Backfill (safe, additive): one class row is created for every
--      distinct students.grade_or_department value that does not have a
--      class yet, and each student is linked to the class whose name
--      matches their grade_or_department text. grade_or_department itself
--      is NOT changed — the app keeps it synced to the class name, so
--      every existing screen/report keeps working. A current academic
--      year is seeded if none exists (name taken from
--      institution_settings.academic_year when set).
--   3. Richer profiles: students gains date_of_birth, gender, address,
--      guardian_relation, guardian_phone2, previous_school,
--      b_form_number, photo_path. teachers gains cnic, salary_basic,
--      bank_name, bank_account, address, photo_path. All optional.
--   4. Photos: creates the PRIVATE storage bucket 'photos' and its
--      access policies (any logged-in user may view via signed URLs;
--      admin / principal / teacher may upload, replace or delete).
--      If the bucket insert in Section 6 fails on your project, create
--      the bucket by hand instead: Dashboard -> Storage -> New bucket
--      -> name "photos", Public = OFF, then re-run this file (the
--      policies part will then apply). (اگر bucket نہ بنے تو Dashboard
--      کے Storage حصے میں "photos" نام کا private bucket بنا کر یہ فائل
--      دوبارہ چلائیں۔)
--
-- ACCESS RULES (RLS, roles from public.profiles via has_role()):
--   * admin / principal : manage structure (add/edit/delete).
--   * teacher / accountant : read structure.
--   * parent / student : read classes/sections/subjects/years/assignments
--     (their timetable needs it), never manage.
--   * Nobody logged out (anon) gets anything.
--
-- APP COMPATIBILITY
--   The v1.1.0 app works before this file runs: the Classes screen shows
--   a setup message naming this file, the student form falls back to the
--   free-text grade field, extra profile fields are saved only once the
--   columns exist (the core record still saves, with a notice), and
--   photo upload explains the setup step. Nothing existing breaks.
--
-- Safe to re-run: tables/columns/indexes use IF NOT EXISTS, policies are
-- dropped and recreated, grants are idempotent, the backfill only adds
-- missing classes and fills empty student links. No data is deleted.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- Section 1: structure tables
-- ----------------------------------------------------------------------------
create table if not exists public.academic_years (
  id         uuid primary key default gen_random_uuid(),
  name       text not null,
  start_date date,
  end_date   date,
  is_current boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.classes (
  id               uuid primary key default gen_random_uuid(),
  name             text not null,
  level_order      integer not null default 0,
  academic_year_id uuid references public.academic_years (id)
                     on delete set null,
  created_at       timestamptz not null default now()
);

create table if not exists public.sections (
  id               uuid primary key default gen_random_uuid(),
  class_id         uuid not null references public.classes (id)
                     on delete cascade,
  name             text not null,
  class_teacher_id uuid references public.teachers (id)
                     on delete set null,
  capacity         integer,
  created_at       timestamptz not null default now()
);

create table if not exists public.subjects (
  id         uuid primary key default gen_random_uuid(),
  name       text not null,
  code       text,
  created_at timestamptz not null default now()
);

-- section_id NULL means "the whole class" (all sections).
create table if not exists public.subject_assignments (
  id         uuid primary key default gen_random_uuid(),
  class_id   uuid not null references public.classes (id)
               on delete cascade,
  section_id uuid references public.sections (id)
               on delete cascade,
  subject_id uuid not null references public.subjects (id)
               on delete cascade,
  teacher_id uuid not null references public.teachers (id)
               on delete cascade,
  created_at timestamptz not null default now()
);

-- Uniqueness, case-/space-insensitive like the Phase 5 identity indexes.
-- The zero-uuid coalesce makes NULL year/section participate in the
-- unique check (Postgres otherwise treats NULLs as all-distinct).
create unique index if not exists academic_years_name_unique_idx
  on public.academic_years (lower(btrim(name)));

create unique index if not exists classes_name_year_unique_idx
  on public.classes (
    lower(btrim(name)),
    coalesce(academic_year_id,
             '00000000-0000-0000-0000-000000000000'::uuid)
  );

create unique index if not exists sections_class_name_unique_idx
  on public.sections (class_id, lower(btrim(name)));

create unique index if not exists subjects_name_unique_idx
  on public.subjects (lower(btrim(name)));

create unique index if not exists subject_assignments_combo_unique_idx
  on public.subject_assignments (
    class_id,
    coalesce(section_id, '00000000-0000-0000-0000-000000000000'::uuid),
    subject_id,
    teacher_id
  );

-- At most one current academic year.
create unique index if not exists academic_years_one_current_idx
  on public.academic_years (is_current)
  where is_current;


-- ----------------------------------------------------------------------------
-- Section 2: student class/section links + richer profile columns
--   FKs are added in a DO block so a column left behind by a partial
--   earlier run still gets its foreign key.
-- ----------------------------------------------------------------------------
alter table public.students
  add column if not exists class_id uuid,
  add column if not exists section_id uuid,
  add column if not exists date_of_birth date,
  add column if not exists gender text,
  add column if not exists address text,
  add column if not exists guardian_relation text,
  add column if not exists guardian_phone2 text,
  add column if not exists previous_school text,
  add column if not exists b_form_number text,
  add column if not exists photo_path text;

alter table public.teachers
  add column if not exists cnic text,
  add column if not exists salary_basic numeric,
  add column if not exists bank_name text,
  add column if not exists bank_account text,
  add column if not exists address text,
  add column if not exists photo_path text;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'students_class_id_fkey'
      and conrelid = 'public.students'::regclass
  ) then
    alter table public.students
      add constraint students_class_id_fkey
      foreign key (class_id) references public.classes (id)
      on delete set null;
  end if;

  if not exists (
    select 1 from pg_constraint
    where conname = 'students_section_id_fkey'
      and conrelid = 'public.students'::regclass
  ) then
    alter table public.students
      add constraint students_section_id_fkey
      foreign key (section_id) references public.sections (id)
      on delete set null;
  end if;
end $$;

create index if not exists students_class_id_idx
  on public.students (class_id);
create index if not exists students_section_id_idx
  on public.students (section_id);
create index if not exists sections_class_id_idx
  on public.sections (class_id);
create index if not exists subject_assignments_class_id_idx
  on public.subject_assignments (class_id);


-- ----------------------------------------------------------------------------
-- Section 3: seed a current academic year (only when none is current)
--   Name comes from institution_settings.academic_year when the madrasa
--   has set one there (that is what receipts/reports already print);
--   otherwise the current calendar year. Existing years are never
--   renamed; if years exist but none is current, the newest is marked.
-- ----------------------------------------------------------------------------
do $$
declare
  settings_year text;
begin
  if exists (select 1 from public.academic_years where is_current) then
    return;
  end if;

  if exists (select 1 from public.academic_years) then
    update public.academic_years
    set is_current = true
    where id = (
      select id from public.academic_years
      order by created_at desc, name desc
      limit 1
    );
    return;
  end if;

  select nullif(btrim(academic_year), '')
    into settings_year
  from public.institution_settings
  order by academic_year nulls last
  limit 1;

  insert into public.academic_years (name, is_current)
  values (
    coalesce(settings_year, extract(year from current_date)::integer::text),
    true
  )
  on conflict do nothing;

  -- If the insert was skipped by a name conflict, still guarantee a
  -- current year exists.
  if not exists (select 1 from public.academic_years where is_current) then
    update public.academic_years
    set is_current = true
    where id = (
      select id from public.academic_years
      order by created_at desc, name desc
      limit 1
    );
  end if;
end $$;


-- ----------------------------------------------------------------------------
-- Section 4: backfill classes from students.grade_or_department
--   One class per distinct non-empty grade/department text (matched
--   case-/space-insensitively, in any academic year, so re-running
--   never duplicates). New classes belong to the current academic
--   year and get a level_order following alphabetical order after any
--   classes that already exist. Then students with no class link yet
--   are linked by the same name match. Students whose grade text is
--   empty stay unlinked (assign them from the app).
-- ----------------------------------------------------------------------------
insert into public.classes (name, level_order, academic_year_id)
select
  grades.grade_name,
  coalesce((select max(level_order) from public.classes), 0)
    + row_number() over (order by lower(grades.grade_name)),
  (select id from public.academic_years where is_current limit 1)
from (
  select distinct on (lower(btrim(grade_or_department)))
    btrim(grade_or_department) as grade_name
  from public.students
  where grade_or_department is not null
    and btrim(grade_or_department) <> ''
  order by lower(btrim(grade_or_department)), btrim(grade_or_department)
) grades
where not exists (
  select 1 from public.classes c
  where lower(btrim(c.name)) = lower(grades.grade_name)
);

update public.students s
set class_id = c.id
from public.classes c
where s.class_id is null
  and s.grade_or_department is not null
  and btrim(s.grade_or_department) <> ''
  and lower(btrim(c.name)) = lower(btrim(s.grade_or_department));


-- ----------------------------------------------------------------------------
-- Section 5: Row Level Security + grants for the structure tables
--   Read: every known role (parent/student need class/section/subject
--   names for their timetable). Manage: admin/principal only — the same
--   people who may add/edit student and teacher records.
-- ----------------------------------------------------------------------------
alter table public.academic_years      enable row level security;
alter table public.classes             enable row level security;
alter table public.sections            enable row level security;
alter table public.subjects            enable row level security;
alter table public.subject_assignments enable row level security;

-- academic_years
drop policy if exists "academic_years_select_all_roles"
  on public.academic_years;
create policy "academic_years_select_all_roles"
  on public.academic_years for select to authenticated
  using (public.has_role(
    'admin', 'principal', 'accountant', 'teacher', 'parent', 'student'));

drop policy if exists "academic_years_insert_admin_principal"
  on public.academic_years;
create policy "academic_years_insert_admin_principal"
  on public.academic_years for insert to authenticated
  with check (public.has_role('admin', 'principal'));

drop policy if exists "academic_years_update_admin_principal"
  on public.academic_years;
create policy "academic_years_update_admin_principal"
  on public.academic_years for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "academic_years_delete_admin_principal"
  on public.academic_years;
create policy "academic_years_delete_admin_principal"
  on public.academic_years for delete to authenticated
  using (public.has_role('admin', 'principal'));

-- classes
drop policy if exists "classes_select_all_roles" on public.classes;
create policy "classes_select_all_roles"
  on public.classes for select to authenticated
  using (public.has_role(
    'admin', 'principal', 'accountant', 'teacher', 'parent', 'student'));

drop policy if exists "classes_insert_admin_principal" on public.classes;
create policy "classes_insert_admin_principal"
  on public.classes for insert to authenticated
  with check (public.has_role('admin', 'principal'));

drop policy if exists "classes_update_admin_principal" on public.classes;
create policy "classes_update_admin_principal"
  on public.classes for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "classes_delete_admin_principal" on public.classes;
create policy "classes_delete_admin_principal"
  on public.classes for delete to authenticated
  using (public.has_role('admin', 'principal'));

-- sections
drop policy if exists "sections_select_all_roles" on public.sections;
create policy "sections_select_all_roles"
  on public.sections for select to authenticated
  using (public.has_role(
    'admin', 'principal', 'accountant', 'teacher', 'parent', 'student'));

drop policy if exists "sections_insert_admin_principal" on public.sections;
create policy "sections_insert_admin_principal"
  on public.sections for insert to authenticated
  with check (public.has_role('admin', 'principal'));

drop policy if exists "sections_update_admin_principal" on public.sections;
create policy "sections_update_admin_principal"
  on public.sections for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "sections_delete_admin_principal" on public.sections;
create policy "sections_delete_admin_principal"
  on public.sections for delete to authenticated
  using (public.has_role('admin', 'principal'));

-- subjects
drop policy if exists "subjects_select_all_roles" on public.subjects;
create policy "subjects_select_all_roles"
  on public.subjects for select to authenticated
  using (public.has_role(
    'admin', 'principal', 'accountant', 'teacher', 'parent', 'student'));

drop policy if exists "subjects_insert_admin_principal" on public.subjects;
create policy "subjects_insert_admin_principal"
  on public.subjects for insert to authenticated
  with check (public.has_role('admin', 'principal'));

drop policy if exists "subjects_update_admin_principal" on public.subjects;
create policy "subjects_update_admin_principal"
  on public.subjects for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "subjects_delete_admin_principal" on public.subjects;
create policy "subjects_delete_admin_principal"
  on public.subjects for delete to authenticated
  using (public.has_role('admin', 'principal'));

-- subject_assignments
drop policy if exists "subject_assignments_select_all_roles"
  on public.subject_assignments;
create policy "subject_assignments_select_all_roles"
  on public.subject_assignments for select to authenticated
  using (public.has_role(
    'admin', 'principal', 'accountant', 'teacher', 'parent', 'student'));

drop policy if exists "subject_assignments_insert_admin_principal"
  on public.subject_assignments;
create policy "subject_assignments_insert_admin_principal"
  on public.subject_assignments for insert to authenticated
  with check (public.has_role('admin', 'principal'));

drop policy if exists "subject_assignments_update_admin_principal"
  on public.subject_assignments;
create policy "subject_assignments_update_admin_principal"
  on public.subject_assignments for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "subject_assignments_delete_admin_principal"
  on public.subject_assignments;
create policy "subject_assignments_delete_admin_principal"
  on public.subject_assignments for delete to authenticated
  using (public.has_role('admin', 'principal'));

-- Table-level grants (RLS still restricts rows by role; anon gets
-- nothing). students/teachers re-asserted for the new columns' sake —
-- harmless if fix_table_grants.sql already ran.
grant select, insert, update, delete on
  public.academic_years,
  public.classes,
  public.sections,
  public.subjects,
  public.subject_assignments,
  public.students,
  public.teachers
to authenticated;


-- ----------------------------------------------------------------------------
-- Section 6: private 'photos' storage bucket + policies
--   Bucket is PRIVATE: photos are shown through short-lived signed
--   URLs, never public links. Any logged-in user may view (signed URL
--   creation checks the select policy); admin/principal/teacher may
--   upload/replace/delete (teachers update their own/class photos).
--   Paths used by the app: students/<student-id>.jpg,
--   teachers/<teacher-id>.jpg.
--
--   If the INSERT below errors on your project (some projects restrict
--   it), create the bucket manually — Dashboard -> Storage -> New
--   bucket -> name "photos", Public OFF — then re-run this file so the
--   policies are applied.
-- ----------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit,
                             allowed_mime_types)
values (
  'photos',
  'photos',
  false,
  5242880, -- 5 MB; the app already shrinks photos before upload
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "photos_select_authenticated" on storage.objects;
create policy "photos_select_authenticated"
  on storage.objects for select to authenticated
  using (bucket_id = 'photos');

drop policy if exists "photos_insert_staff" on storage.objects;
create policy "photos_insert_staff"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'photos'
    and public.has_role('admin', 'principal', 'teacher')
  );

drop policy if exists "photos_update_staff" on storage.objects;
create policy "photos_update_staff"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'photos'
    and public.has_role('admin', 'principal', 'teacher')
  )
  with check (
    bucket_id = 'photos'
    and public.has_role('admin', 'principal', 'teacher')
  );

drop policy if exists "photos_delete_staff" on storage.objects;
create policy "photos_delete_staff"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'photos'
    and public.has_role('admin', 'principal', 'teacher')
  );


-- ----------------------------------------------------------------------------
-- Section 7: verification queries (read-only, commented out)
--   Run these after the file and share the results for confirmation.
--   Expected: 5 structure tables; 1 current academic year; classes
--   backfilled from grade text with students linked; new profile
--   columns present; 'photos' bucket private with 4 policies.
-- ----------------------------------------------------------------------------
-- select table_name from information_schema.tables
-- where table_schema = 'public'
--   and table_name in ('academic_years', 'classes', 'sections',
--                      'subjects', 'subject_assignments')
-- order by table_name;
--
-- select id, name, start_date, end_date, is_current
-- from public.academic_years order by created_at;
--
-- select c.name as class_name, c.level_order,
--        count(s.id) as linked_students
-- from public.classes c
-- left join public.students s on s.class_id = c.id
-- group by c.id, c.name, c.level_order
-- order by c.level_order, c.name;
--
-- -- Students still not linked to a class (empty grade text, or a grade
-- -- added after this file ran). Assign them from the app.
-- select roll_number, full_name, grade_or_department
-- from public.students
-- where class_id is null
-- order by roll_number;
--
-- select table_name, column_name, data_type
-- from information_schema.columns
-- where table_schema = 'public'
--   and ((table_name = 'students' and column_name in
--          ('class_id', 'section_id', 'date_of_birth', 'gender',
--           'address', 'guardian_relation', 'guardian_phone2',
--           'previous_school', 'b_form_number', 'photo_path'))
--     or (table_name = 'teachers' and column_name in
--          ('cnic', 'salary_basic', 'bank_name', 'bank_account',
--           'address', 'photo_path')))
-- order by table_name, column_name;
--
-- select id, name, public, file_size_limit from storage.buckets
-- where id = 'photos';
--
-- select policyname, cmd from pg_policies
-- where schemaname = 'storage' and tablename = 'objects'
--   and policyname like 'photos_%'
-- order by policyname;
--
-- select tablename, policyname, cmd from pg_policies
-- where schemaname = 'public'
--   and tablename in ('academic_years', 'classes', 'sections',
--                     'subjects', 'subject_assignments')
-- order by tablename, cmd;

-- Done. Phase 6a structure + profiles/photos applied.
