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
