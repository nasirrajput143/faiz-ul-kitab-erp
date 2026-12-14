-- ============================================================================
-- Faiz-ul-Kitab ERP — Phase 8: daily operations
--   admission applications, library, documents, notification queue
-- ============================================================================
-- Run this ONE file in the Supabase Dashboard SQL Editor, AFTER all
-- Phase 1/3/5/6/7 files (see supabase/README.md for the full order).
-- Idempotent and additive only: running it twice is safe, and it
-- does not alter or drop any existing table or data.
--
-- Creates:
--   1. admission_applications — admission enquiries/applications
--      (inquiry -> applied -> test -> interview -> accepted /
--      rejected / waitlisted, admin/principal only;
--      converted_student_id links the student record created on
--      acceptance).
--   2. library_books + library_issues — catalog and loans to
--      students/teachers, with optional per-day fine
--      (institution_settings.library_fine_per_day, default 0 = OFF).
--   3. documents — metadata for uploaded files (B-form, CNIC,
--      certificates...) stored in the PRIVATE 'documents' bucket.
--   4. notifications — the outgoing notification queue, waiting to be
--      sent/shown (push/in-app/WhatsApp/SMS), one row per recipient.
-- Row Level Security + grants are included for every table, plus
-- the private documents storage bucket and its policies.
--
-- ACCESS RULES (RLS, roles from public.profiles via has_role()):
--   admission_applications: admin/principal only, everything.
--   library_books:  every signed-in role may read the catalog;
--                   admin/principal/teacher add/edit/delete.
--   library_issues: admin/principal/teacher manage all loans;
--                   a student reads their own loans, a parent reads
--                   their linked children's loans (parent_links, or
--                   the legacy students.user_id link).
--   documents:      admin/principal manage all; a teacher manages
--                   documents they uploaded / their own teacher
--                   documents; a parent reads their linked
--                   children's documents; a student reads their own.
--   notifications: admin/principal insert/read/manage; every
--                   user reads (and marks read) their own rows.
--   documents bucket (storage): private; any signed-in user may
--                   read via signed URLs, admin/principal/teacher
--                   may upload/replace/delete (same pragmatic rule
--                   as the Phase 6a 'photos' bucket).
--   Nobody logged out (anon) gets anything.
--
-- APP COMPATIBILITY
--   The app works before this file runs: the new screens show an
--   Urdu setup message naming supabase/phase8_daily.sql and
--   everything existing keeps working.
--
-- After running, run supabase/phase8_verify.sql (read-only) — every
-- row should say OK.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- Section 0: helper functions (Phase 1 / 3 / 7 style, re-asserted)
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
-- Section 1: admission_applications
--   One row per admission enquiry/application, moving through
--   inquiry -> applied -> test -> interview -> accepted / rejected /
--   waitlisted (waitlist_position orders the queue).
--   desired_class_text is the class asked for (free text);
--   desired_class_id optionally links the real Phase 6a class.
--   converted_student_id links the student record created when an
--   accepted application is converted. decided_by / created_by are
--   plain uuids (auth ids), no FK — same convention as earlier
--   phases.
-- ----------------------------------------------------------------------------
create table if not exists public.admission_applications (
  id                   uuid primary key default gen_random_uuid(),
  applicant_name       text not null,
  father_name          text,
  guardian_name        text,
  guardian_phone       text,
  guardian_relation    text,
  date_of_birth        date,
  gender               text,
  desired_class_id     uuid references public.classes (id)
                       on delete set null,
  desired_class_text   text,
  previous_school      text,
  address              text,
  source               text,
  status               text not null default 'inquiry'
                       check (status in ('inquiry', 'applied', 'test',
                                         'interview', 'waitlisted',
                                         'accepted', 'rejected')),
  waitlist_position    integer,
  notes                text,
  applied_at           timestamptz,
  decided_at           timestamptz,
  decided_by           uuid,
  converted_student_id uuid references public.students (id)
                       on delete set null,
  created_by           uuid,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now()
);

-- If an earlier partial version of this table exists, add any
-- missing columns (additive, safe to re-run).
alter table public.admission_applications
  add column if not exists father_name          text,
  add column if not exists guardian_name        text,
  add column if not exists guardian_phone       text,
  add column if not exists guardian_relation    text,
  add column if not exists date_of_birth        date,
  add column if not exists gender               text,
  add column if not exists desired_class_id     uuid
    references public.classes (id) on delete set null,
  add column if not exists desired_class_text   text,
  add column if not exists previous_school      text,
  add column if not exists address              text,
  add column if not exists source               text,
  add column if not exists waitlist_position    integer,
  add column if not exists notes                text,
  add column if not exists applied_at           timestamptz,
  add column if not exists decided_at           timestamptz,
  add column if not exists decided_by           uuid,
  add column if not exists converted_student_id uuid
    references public.students (id) on delete set null,
  add column if not exists created_by           uuid,
  add column if not exists updated_at           timestamptz
    not null default now();

create index if not exists admission_applications_status_idx
  on public.admission_applications (status);
create index if not exists admission_applications_created_idx
  on public.admission_applications (created_at desc);
create index if not exists admission_applications_converted_idx
  on public.admission_applications (converted_student_id);


-- ----------------------------------------------------------------------------
-- Section 2: library_books + library_issues
--   Available copies are computed in the app:
--   total_copies - (issues with returned_at is null).
--   member_id is a plain uuid (students.id or teachers.id per
--   member_type), no FK, so loan history survives a person record
--   being removed; member_name is a snapshot from issue time.
--   Deleting a book that has any loan history is blocked by the FK
--   (on delete restrict) and by the app.
-- ----------------------------------------------------------------------------
create table if not exists public.library_books (
  id           uuid primary key default gen_random_uuid(),
  title        text not null,
  author       text,
  category     text,
  isbn         text,
  total_copies integer not null default 1 check (total_copies >= 0),
  shelf        text,
  created_at   timestamptz not null default now()
);

create table if not exists public.library_issues (
  id           uuid primary key default gen_random_uuid(),
  book_id      uuid not null references public.library_books (id)
               on delete restrict,
  member_type  text not null check (member_type in ('student', 'teacher')),
  member_id    uuid not null,
  member_name  text not null default '',
  issued_at    timestamptz not null default now(),
  due_date     date not null,
  returned_at  timestamptz,
  fine_amount  numeric not null default 0 check (fine_amount >= 0),
  fine_paid    boolean not null default false,
  created_by   uuid,
  created_at   timestamptz not null default now(),
  check (returned_at is null or returned_at >= issued_at)
);

create index if not exists library_books_title_idx
  on public.library_books (title);
create index if not exists library_books_category_idx
  on public.library_books (category);
create index if not exists library_issues_book_idx
  on public.library_issues (book_id);
create index if not exists library_issues_member_idx
  on public.library_issues (member_type, member_id);
create index if not exists library_issues_active_idx
  on public.library_issues (due_date) where returned_at is null;

-- Library fine setting: rupees per overdue day. Default 0 = fine
-- OFF; an admin/principal turns it on from the Library screen.
alter table public.institution_settings
  add column if not exists library_fine_per_day numeric not null default 0;


-- ----------------------------------------------------------------------------
-- Section 3: documents (metadata; files live in the private
-- 'documents' storage bucket, Section 6)
--   owner_type + owner_id say whose document it is (a student or
--   teacher record id; owner_id is null only for institution
--   documents). storage_path is the object path inside the bucket,
--   e.g. students/<student-id>/<file>.pdf.
-- ----------------------------------------------------------------------------
create table if not exists public.documents (
  id           uuid primary key default gen_random_uuid(),
  owner_type   text not null default 'student'
               check (owner_type in ('student', 'teacher', 'institution')),
  owner_id     uuid,
  doc_type     text,
  title        text not null default '',
  storage_path text not null,
  file_name    text,
  mime_type    text,
  size_bytes   bigint,
  notes        text,
  uploaded_by  uuid,
  created_at   timestamptz not null default now(),
  check (
    (owner_type in ('student', 'teacher') and owner_id is not null)
    or owner_type = 'institution'
  )
);

alter table public.documents
  add column if not exists owner_id    uuid,
  add column if not exists doc_type    text,
  add column if not exists file_name   text,
  add column if not exists mime_type   text,
  add column if not exists size_bytes  bigint,
  add column if not exists notes       text,
  add column if not exists uploaded_by uuid;

create index if not exists documents_owner_idx
  on public.documents (owner_type, owner_id);
create index if not exists documents_uploaded_by_idx
  on public.documents (uploaded_by);
create index if not exists documents_created_idx
  on public.documents (created_at desc);


-- ----------------------------------------------------------------------------
-- Section 4: notifications (the notification queue)
--   One row per queued notification. Either user_id names one
--   recipient (their auth id) or audience names a group
--   ('all'/'students'/'teachers'/'parents'/'admin') that the
--   future sender resolves to device_tokens; data carries extras
--   as jsonb (e.g. {"kind": "fee_due", "student_id": "..."}).
--   status: queued -> sent/failed (sender), read (recipient opened
--   it). Nothing sends automatically yet: rows wait for the sender
--   (the push Edge Function template reads device_tokens).
-- ----------------------------------------------------------------------------
create table if not exists public.notifications (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid,
  audience     text
               check (audience is null or audience in
                      ('all', 'students', 'teachers', 'parents', 'admin')),
  title        text not null,
  body         text not null default '',
  category     text,
  channel      text not null default 'push'
               check (channel in ('in_app', 'push', 'whatsapp', 'sms')),
  status       text not null default 'queued'
               check (status in ('queued', 'pending', 'sent', 'failed',
                                 'read', 'cancelled')),
  data         jsonb,
  scheduled_at timestamptz,
  sent_at      timestamptz,
  read_at      timestamptz,
  error        text,
  created_by   uuid,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

alter table public.notifications
  add column if not exists audience     text,
  add column if not exists category     text,
  add column if not exists data         jsonb,
  add column if not exists scheduled_at timestamptz,
  add column if not exists sent_at      timestamptz,
  add column if not exists read_at      timestamptz,
  add column if not exists error        text,
  add column if not exists created_by   uuid,
  add column if not exists updated_at   timestamptz not null default now();

create index if not exists notifications_user_idx
  on public.notifications (user_id, created_at desc);
create index if not exists notifications_status_idx
  on public.notifications (status, scheduled_at);


-- ----------------------------------------------------------------------------
-- Section 5: Row Level Security + grants
-- ----------------------------------------------------------------------------
alter table public.admission_applications enable row level security;
alter table public.library_books          enable row level security;
alter table public.library_issues         enable row level security;
alter table public.documents              enable row level security;
alter table public.notifications     enable row level security;

-- admission_applications: admin/principal only, everything.
drop policy if exists "admission_applications_select_admin_principal"
  on public.admission_applications;
create policy "admission_applications_select_admin_principal"
  on public.admission_applications for select to authenticated
  using (public.has_role('admin', 'principal'));

drop policy if exists "admission_applications_insert_admin_principal"
  on public.admission_applications;
create policy "admission_applications_insert_admin_principal"
  on public.admission_applications for insert to authenticated
  with check (
    public.has_role('admin', 'principal')
    and (created_by is null or created_by = auth.uid())
  );

drop policy if exists "admission_applications_update_admin_principal"
  on public.admission_applications;
create policy "admission_applications_update_admin_principal"
  on public.admission_applications for update to authenticated
  using (public.has_role('admin', 'principal'))
  with check (public.has_role('admin', 'principal'));

drop policy if exists "admission_applications_delete_admin_principal"
  on public.admission_applications;
create policy "admission_applications_delete_admin_principal"
  on public.admission_applications for delete to authenticated
  using (public.has_role('admin', 'principal'));

-- library_books: catalog readable by every signed-in role (a
-- student/parent browsing titles is harmless and their loan list
-- needs book titles); manage admin/principal/teacher.
drop policy if exists "library_books_select_authenticated"
  on public.library_books;
create policy "library_books_select_authenticated"
  on public.library_books for select to authenticated
  using (
    public.has_role('admin', 'principal', 'accountant',
                    'teacher', 'parent', 'student')
  );

drop policy if exists "library_books_insert_staff"
  on public.library_books;
create policy "library_books_insert_staff"
  on public.library_books for insert to authenticated
  with check (public.has_role('admin', 'principal', 'teacher'));

drop policy if exists "library_books_update_staff"
  on public.library_books;
create policy "library_books_update_staff"
  on public.library_books for update to authenticated
  using (public.has_role('admin', 'principal', 'teacher'))
  with check (public.has_role('admin', 'principal', 'teacher'));

drop policy if exists "library_books_delete_staff"
  on public.library_books;
create policy "library_books_delete_staff"
  on public.library_books for delete to authenticated
  using (public.has_role('admin', 'principal', 'teacher'));

-- library_issues: staff manage all; student own loans; parent
-- linked children's loans.
drop policy if exists "library_issues_select_staff_or_own"
  on public.library_issues;
create policy "library_issues_select_staff_or_own"
  on public.library_issues for select to authenticated
  using (
    public.has_role('admin', 'principal', 'teacher')
    or (
      member_type = 'student'
      and (
        public.is_linked_student(member_id::text)
        or public.is_parent_of_student(member_id)
      )
    )
    or (
      member_type = 'teacher'
      and public.is_own_teacher(member_id)
    )
  );

drop policy if exists "library_issues_insert_staff"
  on public.library_issues;
create policy "library_issues_insert_staff"
  on public.library_issues for insert to authenticated
  with check (
    public.has_role('admin', 'principal', 'teacher')
    and (created_by is null or created_by = auth.uid())
  );

drop policy if exists "library_issues_update_staff"
  on public.library_issues;
create policy "library_issues_update_staff"
  on public.library_issues for update to authenticated
  using (public.has_role('admin', 'principal', 'teacher'))
  with check (public.has_role('admin', 'principal', 'teacher'));

drop policy if exists "library_issues_delete_staff"
  on public.library_issues;
create policy "library_issues_delete_staff"
  on public.library_issues for delete to authenticated
  using (public.has_role('admin', 'principal', 'teacher'));

-- documents: admin/principal manage all; teacher manages documents
-- they uploaded or their own teacher documents; parent reads
-- linked children's; student reads their own.
drop policy if exists "documents_select_scoped"
  on public.documents;
create policy "documents_select_scoped"
  on public.documents for select to authenticated
  using (
    public.has_role('admin', 'principal')
    or uploaded_by = auth.uid()
    or (
      owner_type = 'teacher'
      and owner_id is not null
      and public.is_own_teacher(owner_id)
    )
    or (
      owner_type = 'student'
      and owner_id is not null
      and (
        public.is_linked_student(owner_id::text)
        or public.is_parent_of_student(owner_id)
      )
    )
  );

drop policy if exists "documents_insert_scoped"
  on public.documents;
create policy "documents_insert_scoped"
  on public.documents for insert to authenticated
  with check (
    (
      public.has_role('admin', 'principal')
      and (uploaded_by is null or uploaded_by = auth.uid())
    )
    or (
      public.has_role('teacher')
      and uploaded_by = auth.uid()
    )
  );

drop policy if exists "documents_update_scoped"
  on public.documents;
create policy "documents_update_scoped"
  on public.documents for update to authenticated
  using (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and uploaded_by = auth.uid())
  )
  with check (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and uploaded_by = auth.uid())
  );

drop policy if exists "documents_delete_scoped"
  on public.documents;
create policy "documents_delete_scoped"
  on public.documents for delete to authenticated
  using (
    public.has_role('admin', 'principal')
    or (public.has_role('teacher') and uploaded_by = auth.uid())
  );

-- notifications: admin/principal insert/read/manage; a user
-- reads and marks-read their own rows (update stays scoped to
-- rows addressed to them).
drop policy if exists "notifications_select_own_or_manager"
  on public.notifications;
create policy "notifications_select_own_or_manager"
  on public.notifications for select to authenticated
  using (
    public.has_role('admin', 'principal')
    or user_id = auth.uid()
  );

drop policy if exists "notifications_insert_admin_principal"
  on public.notifications;
create policy "notifications_insert_admin_principal"
  on public.notifications for insert to authenticated
  with check (
    public.has_role('admin', 'principal')
    and (created_by is null or created_by = auth.uid())
  );

drop policy if exists "notifications_update_own_or_manager"
  on public.notifications;
create policy "notifications_update_own_or_manager"
  on public.notifications for update to authenticated
  using (
    public.has_role('admin', 'principal')
    or user_id = auth.uid()
  )
  with check (
    public.has_role('admin', 'principal')
    or user_id = auth.uid()
  );

drop policy if exists "notifications_delete_admin_principal"
  on public.notifications;
create policy "notifications_delete_admin_principal"
  on public.notifications for delete to authenticated
  using (public.has_role('admin', 'principal'));

-- Table-level grants (RLS above does the real fencing; without
-- these grants PostgREST returns 42501 even when a policy would
-- allow the row — the Phase 6 grant lesson). anon gets nothing.
grant select, insert, update, delete on
  public.admission_applications,
  public.library_books,
  public.library_issues,
  public.documents,
  public.notifications
to authenticated;


-- ----------------------------------------------------------------------------
-- Section 6: private 'documents' storage bucket + policies
--   Same pragmatic rule as the Phase 6a 'photos' bucket: the bucket
--   is PRIVATE (files are shown through short-lived signed URLs,
--   never public links); any signed-in user may read (signed-URL
--   creation checks the select policy — the documents metadata RLS
--   above decides who can discover a path); admin/principal/teacher
--   may upload/replace/delete. Paths used by the app:
--   students/<student-id>/<file>, teachers/<teacher-id>/<file>,
--   institution/<file>.
--
--   If the INSERT below errors on your project (some projects
--   restrict it), create the bucket manually — Dashboard ->
--   Storage -> New bucket -> name "documents", Public OFF — then
--   re-run this file so the policies are applied.
-- ----------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit,
                             allowed_mime_types)
values (
  'documents',
  'documents',
  false,
  10485760, -- 10 MB
  array[
    'application/pdf',
    'image/jpeg', 'image/png', 'image/webp', 'image/gif',
    'application/msword',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.ms-excel',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
  ]
)
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "documents_select_authenticated" on storage.objects;
create policy "documents_select_authenticated"
  on storage.objects for select to authenticated
  using (bucket_id = 'documents');

drop policy if exists "documents_insert_staff" on storage.objects;
create policy "documents_insert_staff"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'documents'
    and public.has_role('admin', 'principal', 'teacher')
  );

drop policy if exists "documents_update_staff" on storage.objects;
create policy "documents_update_staff"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'documents'
    and public.has_role('admin', 'principal', 'teacher')
  )
  with check (
    bucket_id = 'documents'
    and public.has_role('admin', 'principal', 'teacher')
  );

drop policy if exists "documents_delete_staff" on storage.objects;
create policy "documents_delete_staff"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'documents'
    and public.has_role('admin', 'principal', 'teacher')
  );


-- ----------------------------------------------------------------------------
-- Section 7: verification queries (read-only, commented out)
--   Or simply run supabase/phase8_verify.sql — every row OK.
--   Expected: 5 tables; RLS on all 5; 20 policies (4 per table);
--   library_fine_per_day column present (0 = fine off);
--   'documents' bucket private with 4 storage policies.
-- ----------------------------------------------------------------------------
-- select table_name from information_schema.tables
-- where table_schema = 'public'
--   and table_name in ('admission_applications', 'library_books',
--                      'library_issues', 'documents',
--                      'notifications')
-- order by table_name;
--
-- select tablename, count(*) as policies
-- from pg_policies
-- where schemaname = 'public'
--   and tablename in ('admission_applications', 'library_books',
--                     'library_issues', 'documents',
--                     'notifications')
-- group by tablename
-- order by tablename;
--
-- select library_fine_per_day from public.institution_settings;
--
-- select id, public from storage.buckets where id = 'documents';
-- select policyname, cmd from pg_policies
-- where schemaname = 'storage' and tablename = 'objects'
--   and policyname like 'documents_%'
-- order by policyname;
