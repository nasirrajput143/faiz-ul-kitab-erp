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
