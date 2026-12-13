# Supabase SQL — Faiz-ul-Kitab ERP

Database changes are applied manually by the project owner in the
Supabase Dashboard **SQL Editor**. No database password or service-role
key is stored in this repository or shared in chat.

## Phase 1 — run in this exact order

1. **Check your admin profile first** (read-only):

   ```sql
   select id, full_name, email, role from public.profiles;
   ```

   Your own login must appear with role `admin`. If it does not, stop
   and use the commented snippet in Section 9 of
   `phase1_rls_policies.sql` before continuing — otherwise the new
   security rules could lock you out of the app data.

2. **`phase1_missing_tables.sql`** — creates `student_diaries`,
   `exam_results`, `notices`, `timetable_entries` (the tables the app
   already expected) with Row Level Security switched on.

3. **`phase1_rls_policies.sql`** — replaces all access policies on the
   12 app tables with role-based rules (admin / principal / accountant /
   teacher / parent / student, roles read from `public.profiles`).

4. **Verify** — run the read-only query in Section 8 of
   `phase1_rls_policies.sql` and share the result for confirmation.

Both Phase 1 files are idempotent: running them twice is safe.

## Documentation only

- `schema_snapshot.sql` records the shape of the 8 pre-existing tables
  (`profiles`, `students`, `teachers`, `attendance_records`,
  `fee_vouchers`, `financial_transactions`, `hifz_records`,
  `institution_settings`). Do **not** run it on the live database.

## Phase 2 — admin creates user accounts (no SQL to run)

Settings → **User Accounts** (admin only) creates teacher / parent /
student (also accountant / principal) logins from inside the app. No
service-role key is stored in the app or this repository.

How it works:

1. The new auth user is created with a **secondary** Supabase client
   (public URL + publishable anon key, `auth.signUp`), so the admin's own
   session is untouched and the admin stays signed in.
2. The app then inserts the `public.profiles` row (id, full_name, email,
   role) and, when a record is chosen, sets `students.user_id` /
   `teachers.user_id` — both using the admin's session, which the Phase 1
   RLS policies already allow for admins.

Limits to know:

- **Email confirmation:** if it is enabled in Supabase Auth
  (Authentication → Providers → Email), the new user must confirm their
  email before they can sign in. The app reports "confirmation pending"
  and still saves the profile/link. To let users sign in immediately
  with the temporary password, disable "Confirm email" there.
- **Already-registered email:** sign-up reports it and nothing is
  created or overwritten. Reset that account's password in the
  dashboard instead.
- **No admin creation, disabling, or deletion of logins** from the app:
  those need the Supabase dashboard (Authentication → Users). The app
  also cannot force-confirm an email or change another user's password.
- **One link per student record:** `students.user_id` holds a single
  login shared by the student and parent roles, so linking a parent to
  a child replaces any student login linked to that record (the form
  marks records that are already linked).
- **Partial failure:** if the profile insert or link update fails after
  the auth user was created, the app shows the new user id; add/fix the
  `profiles` row (or the record's `user_id`) manually in the dashboard.

## Phase 3 — parent multi-child links + Hifz remarks (one SQL file)

Run **`phase3_parent_links.sql`** in the SQL Editor, after both Phase 1
files (Phase 2 needed no SQL). It is idempotent: running it twice is
safe and never duplicates links.

What it does:

1. Creates **`parent_links`** (one row per parent login + child), so a
   parent account can be linked to **many children** (siblings), and a
   child can be linked to more than one parent login. The old single
   slot `students.user_id` is no longer used for parents — it stays the
   student's own login link, so linking a parent no longer replaces a
   child's student login.
2. Adds the `is_parent_of_student(...)` helper and extends exactly six
   SELECT policies (`students`, `fee_vouchers`, `attendance_records`,
   `exam_results`, `hifz_records`, `student_diaries`) with
   parent-via-`parent_links` read access. Every existing staff rule is
   preserved; parents remain read-only and see only linked children.
   Attendance links through `person_id` (the student id), never roll
   number, so same-roll children cannot leak into each other's portal.
3. Adds **`hifz_records.teacher_remarks`** so Ustad remarks are stored.
4. Ends with three read-only verification queries (table exists, the
   10 relevant policies, the new column) — share the results for
   confirmation. An optional, commented-out backfill in Section 5
   copies existing `students.user_id` parent links into `parent_links`.

In the app:

- **Settings → User Accounts:** creating a *parent* account now offers
  a checkbox list — tick all siblings. Existing parent accounts show
  their linked children as chips; use **Add Child** to link more, or
  the unlink icon on a chip to remove one. Pre-Phase-3 links
  (`students.user_id`) show as "old link" chips and can be unlinked
  there too.
- **Parent portal:** children load from `parent_links` with the
  existing child switcher. If a parent has no links yet (or the SQL
  has not run), it falls back to the legacy `students.user_id` link,
  so existing parents keep working.
- **Before the SQL is run:** the app degrades gracefully. User
  Accounts shows a setup banner; creating a parent *with* children
  selected is refused **before** any login is created, with a message
  naming this SQL file (no half-created account); creating a parent
  without children still works. Hifz records still save — only the
  remarks are dropped, with a notice naming this SQL file.

## Fix — table-level grants (run after Phase 3)

Run **`fix_table_grants.sql`** in the SQL Editor, after
`phase3_parent_links.sql`. Full run order for a fresh database:

1. `phase1_missing_tables.sql`
2. `phase1_rls_policies.sql`
3. `phase3_parent_links.sql`
4. `fix_table_grants.sql`

Why: RLS policies decide which **rows** each role may touch, but
Postgres checks table-level privileges first. The original 8 tables
were created outside these files and never received grants for the
`authenticated` role, so the installed app could log in but every data
query failed with error **42501** ("permission denied for table
attendance_records"). This file grants select/insert/update/delete on
all 13 app tables to `authenticated`; RLS still restricts every row by
role, and `anon` (not logged in) gets nothing.

The Phase 1 and Phase 3 files now include the same grants, so a fresh
setup works in one pass — running this file afterwards is harmless
(idempotent) and repairs databases set up before the grants were added.
