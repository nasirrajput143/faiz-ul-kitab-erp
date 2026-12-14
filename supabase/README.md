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

## Phase 5 — trust foundation (one SQL file)

Run **`phase5_trust_foundation.sql`** in the SQL Editor, after
`fix_table_grants.sql`. It adds unique roll numbers / employee IDs
(fix any duplicates it reports, then re-run), notice targeting in
RLS, and teacher ownership (`created_by`) on academic records.
Idempotent; the app works the same before and after.

## Phase 6a — structure + profiles & photos (one SQL file)

Run **`phase6a_structure.sql`** in the SQL Editor, after
`phase5_trust_foundation.sql`. Full run order for a fresh database:

1. `phase1_missing_tables.sql`
2. `phase1_rls_policies.sql`
3. `phase3_parent_links.sql`
4. `fix_table_grants.sql`
5. `phase5_trust_foundation.sql`
6. `phase6a_structure.sql`

What it does:

1. Creates **academic_years, classes, sections, subjects,
   subject_assignments** and links students via
   `students.class_id` / `students.section_id`. Admin/principal
   manage structure; teacher/accountant read; parent/student read
   class/section/subject names (their timetable needs it).
2. **Backfills** one class per distinct existing
   `students.grade_or_department` value and links each student to
   the matching class; seeds a current academic year (name from
   `institution_settings.academic_year` when set). The old grade
   text column is kept and the app syncs it to the class name, so
   existing screens/reports keep working.
3. Adds richer profile columns — students: `date_of_birth`,
   `gender`, `address`, `guardian_relation`, `guardian_phone2`,
   `previous_school`, `b_form_number`, `photo_path`; teachers:
   `cnic`, `salary_basic`, `bank_name`, `bank_account`, `address`,
   `photo_path`. All optional.
4. Creates the **private** Storage bucket **`photos`** (student/
   teacher profile pictures, shown via signed URLs; admin/principal/
   teacher may upload). If the bucket insert fails on your project,
   create it by hand — Dashboard → Storage → New bucket → name
   `photos`, Public **OFF** — then re-run this file so the policies
   apply.
5. Ends with read-only verification queries (structure tables,
   current year, backfilled classes with linked-student counts,
   unlinked students, new columns, bucket + policies) — share the
   results for confirmation.

In the app (v1.1.0):

- **Classes & Subjects / کلاسز و مضامین** (drawer + Settings):
  classes, sections with class teacher + capacity, subjects,
  subject assignments, academic years (set current), and bulk
  **promotion** (source → target class/section/year; roll kept
  where free in the target, otherwise next free roll, with counts).
- Student admission/edit: class + section pickers, grade text kept
  synced to the class name; student list and attendance roster can
  filter by class/section.
- Richer student/teacher forms and profiles; profile **photos**
  from camera/gallery (shrunk before upload), initials fallback.
- **Before the SQL is run:** everything degrades gracefully — the
  Classes screen shows an Urdu setup message naming this file, the
  student form falls back to the free-text grade field, extra
  profile details save only once the columns exist (the core record
  still saves, with a notice), and photo upload explains the setup
  step. Nothing existing breaks.

## Phase 6b — finance depth + payroll + donations (one SQL file)

Run **`phase6b_finance.sql`** in the SQL Editor, after
`phase6a_structure.sql`. Full run order for a fresh database:

1. `phase1_missing_tables.sql`
2. `phase1_rls_policies.sql`
3. `phase3_parent_links.sql`
4. `fix_table_grants.sql`
5. `phase5_trust_foundation.sql`
6. `phase6a_structure.sql`
7. `phase6b_finance.sql`

What it does:

1. **Fee structures** per class (monthly amount + optional tuition /
   admission / exam / other heads; one active structure per class +
   academic year), **student concessions** (sibling / scholarship /
   staff / other, percent or fixed), and a **fee_payments** ledger —
   every collection records amount + method (cash/bank/online) +
   receiver, and an admin can reverse a payment with a reason
   (never deleted; the voucher balance is recomputed).
2. `fee_vouchers` gains `discount_amount`, `discount_reason`,
   `late_fine_amount`, `late_fine_reason`, `class_id`.
   Payable = total − discount + fine; balance = payable − paid.
   `institution_settings` gains late-fine settings
   (`late_fine_enabled` default **off**, amount, grace days) —
   nothing is fined until an admin enables it and applies a fine
   per voucher on the Dues screen.
3. **Payroll**: salary profiles (basic + allowance/deduction rows),
   monthly runs (draft → finalized → paid, one per month), payslips
   (bonus, opt-in absent deduction = basic/30 × absent days,
   advance recovery), and salary advances recovered **oldest-first**
   when a run is finalized. Access: admin/principal manage,
   accountant **read-only**, teacher/parent/student none.
4. **Donations**: funds (zakat / sadaqah / general / building /
   other — four defaults seeded) and donations with receipt PDFs.
   Donations are **not** `financial_transactions`: fund balances
   are reported separately and never inflate fee income or net
   balance. Paid payslips likewise appear as a derived payroll
   expense line in Finance overview / reports — do not also enter
   salary as a ledger expense, or it will double-count.

In the app:

- **Fee Structures** (drawer / Finance): structures CRUD, **Bulk
  Generate** monthly vouchers (month + class or all, preview with
  created/duplicate/no-amount counts, concessions applied,
  duplicates skipped per student+month), and late-fine settings.
  Without a structure, a manual amount is used.
- **Concessions**, **Dues & Defaulters** (ageing buckets
  current / 1–30 / 31–60 / 60+ days, per-student totals, WhatsApp
  reminders, apply/waive fine), **Payment History** (search,
  admin reversal), manual discount on any voucher.
- **Donations**: fund balances, add donation (donor optional =
  anonymous), receipt print/share.
- **Payroll**: salary profiles (basic prefilled from the teacher
  record), generate/regenerate draft, adjust payslips, finalize,
  mark paid, payslip PDFs, advances.
- **Before the SQL is run:** existing finance keeps working —
  vouchers, collection (voucher-only update with an Urdu notice
  that payment history was not saved), receipts, CSV, WhatsApp,
  and manual-amount bulk generation. Each new screen shows an
  Urdu setup message naming this file. If Phase 6a has not run,
  fee structures key off grade text instead of classes.

## Phase 6c — exams depth + Hifz depth (one SQL file)

Run **`phase6c_exams_hifz.sql`** in the SQL Editor, after
`phase6b_finance.sql`. Full run order for a fresh database:

1. `phase1_missing_tables.sql`
2. `phase1_rls_policies.sql`
3. `phase3_parent_links.sql`
4. `fix_table_grants.sql`
5. `phase5_trust_foundation.sql`
6. `phase6a_structure.sql`
7. `phase6b_finance.sql`
8. `phase6c_exams_hifz.sql`

What it does:

1. **Real exams**: `exams` (name/term/year/dates, `is_published`),
   `exam_subjects` (per class, total + pass marks) and `exam_marks`
   (per student per subject, absent flag, remarks; re-saving a
   marks grid updates in place). Admin/principal manage and
   publish; teacher enters marks; accountant reads; **parent/
   student see only their linked child's marks in published
   exams** (database-enforced). The old flat `exam_results` rows
   keep working exactly as before.
2. `institution_settings.grading_scale` (jsonb, nullable) — the
   **one** configurable grading scale used on every results screen
   and report card. Null = default A+ ≥90, A ≥80, B ≥70, C ≥60,
   D ≥50, F <50. Edit it in Exams → Grading Scale (admin/principal).
3. **Structured Hifz**: `hifz_records` gains sabaq surah/ayah
   range, sabqi/manzil para numbers, ghalti count, per-component
   grades, target para/date, record type (daily/para test) and
   nazra level/para/page — all additional to the free-text fields.
   `students` gains `hifz_completed_at` + `hifz_sanad_number` for
   the completion action and sanad certificate.

In the app:

- **Exams / امتحانات** (drawer): create/edit exams, publish toggle,
  subjects per class (picker from structure subjects or free text,
  bulk-add class subjects), marks-entry grid (roster by class,
  absent flags, marks ≤ total validation), result sheet with
  subject totals, percentage, grade, **dense-rank class/section
  positions**, pass/fail, and per-student report-card print/share
  (exam/term/year, position, exam-period attendance, signatures).
  Deleting an exam/subject with entered marks is blocked —
  unpublish instead.
- **Portals**: parent/student dashboards and the results page show
  a *Published Exam Results* section (new system) alongside legacy
  results; unpublished exams never reach them.
- **Hifz**: structured entry fields, per-student progress (current
  para, target + days remaining, ghalti trend, nazra, para tests),
  admin/principal **Mark Hifz Completed** (date + sanad number),
  sanad certificate PDF.
- **ID cards** (students/teachers lists + profiles; bulk by
  class/section, photo or initials, 2×5 on A4 with cut guides) and
  **certificates** (leaving/character/merit, editable fields,
  A4 landscape) — these need no new SQL.
- **Before the SQL is run:** everything degrades gracefully — the
  Exams screens show an Urdu setup message naming this file,
  legacy results/report cards keep working, Hifz records save
  without the structured details (Urdu notice), and ID cards /
  certificates work as normal. If Phase 6a has not run, exam
  subjects key off class-name text instead of classes.

## Phase 7 — calendar, leave, audit log, device tokens (one SQL file)

Run **`phase7_operations.sql`** in the SQL Editor, after all Phase 6
files, then run the read-only **`phase7_verify.sql`** — every row
should say `OK`. Full order:

`phase1_missing_tables` → `phase1_rls_policies` →
`phase3_parent_links` → `fix_table_grants` →
`phase5_trust_foundation` → `phase6a_structure` →
`phase6b_finance` → `phase6c_exams_hifz` → **`phase7_operations`**
→ `phase7_verify` (check only).

It creates `calendar_events` (holidays/events/exams by audience),
`leave_applications` (student/teacher leave with admin/principal
approval), `audit_logs` (append-only: who did what; admin/principal
can read, nobody can edit or delete through the app), and
`device_tokens` (only used if the optional Firebase push setup in
`docs/PUSH_SETUP.md` is completed). Idempotent and additive.

Before this SQL is run the app still works: Calendar/Leave/Audit
screens show an Urdu setup message naming the file, attendance and
everything else behave as before, and audit logging silently skips.
CSV import, backup export, pagination, offline cache and the
Urdu/RTL + Hijri features need no SQL.

## Phase 8 — admissions, library, documents, notifications (one SQL file)

Run **`phase8_daily.sql`** in the SQL Editor, after all Phase 7
files, then run the read-only **`phase8_verify.sql`** — every row
should say `OK`. Full order:

`phase1_missing_tables` → `phase1_rls_policies` →
`phase3_parent_links` → `fix_table_grants` →
`phase5_trust_foundation` → `phase6a_structure` →
`phase6b_finance` → `phase6c_exams_hifz` → `phase7_operations`
→ `phase7_verify` (check only) → **`phase8_daily`** →
`phase8_verify` (check only).

It creates `admission_applications` (admission enquiries moving
inquiry → applied → test → interview → accepted/rejected/
waitlisted, admin/principal only),
`library_books` + `library_issues` (catalog and student/teacher
loans; admin/principal/teacher manage, student reads own loans,
parent reads linked children's; optional per-day fine in
`institution_settings.library_fine_per_day`, default **0 = off**),
`documents` metadata plus the **private** Storage bucket
**`documents`** (B-form/CNIC/certificates via signed URLs;
admin/principal manage, teacher manages own uploads, parent reads
linked children's, student reads own), and `notifications` (the notification queue)
(one row per recipient; admin/principal insert/read, each user
reads their own). Idempotent and additive; if the bucket insert
fails on your project, create it by hand — Dashboard → Storage →
New bucket → name `documents`, Public **OFF** — then re-run the
file so the policies apply.

Before this SQL is run the app still works: the new Phase 8
screens show an Urdu setup message naming the file, and everything
existing behaves as before.
