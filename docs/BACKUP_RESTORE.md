# Backup & Restore — Faiz-ul-Kitab (فیض الکتاب)

Phase 7 (workstream D1). In-app screen: **Settings → Backup & Export /
بیک اپ و برآمد** (Admin only).

## What the backup contains

Creating a backup reads every main table from Supabase (students,
teachers, classes/sections/subjects, attendance, fee vouchers &
payments, ledger, Hifz records, exams & results, notices, timetable,
diaries, donations/funds, payroll, parent links, institution settings —
the exact list is `backupTableNames` in
`lib/features/data_tools/backup_export.dart`) and produces:

1. **One JSON bundle** — `faizulkitab_backup_yyyyMMdd_HHmm.json` — the
   complete backup. It has a `manifest` (app version, export time,
   per-table row counts, any skipped tables with the reason, total row
   count) and a `data` object with every table's rows.
2. **One CSV per table** — `faizulkitab_<table>_yyyyMMdd_HHmm.csv` —
   shareable together in one share sheet or individually. Handy for
   opening in Excel; the JSON is the authoritative copy.

There is no zip file (no zip package in the app); the JSON bundle is
the single-file backup.

Notes:

- `profiles` (login accounts/emails) is **not** exported. Login
  accounts are recreated through the app's account management, never
  restored from a file.
- A table that cannot be read (not created yet, or the signed-in role
  has no access) is skipped and recorded in the manifest's
  `skippedTables` — the rest of the backup still completes. Check the
  manifest after exporting; a skipped table means that data is **not**
  in the file.
- Row Level Security still applies: the backup contains only what the
  signed-in Admin may read.

## ⚠️ Keep backups private

The file contains personal data: student/teacher names, phone numbers,
CNICs, fee and salary records. Store copies somewhere safe (e.g. the
admin's own Google Drive / a locked folder), do not forward them on
WhatsApp groups, and delete old copies you no longer need.

Suggested rhythm: create a backup weekly and before any big change
(new academic year, bulk import, promotion), and keep the last few.

## Restore (manual, by design)

There is **no automatic restore button**, deliberately: restoring
overwrites live data, and a one-tap restore from a phone is too easy
to trigger by accident or with the wrong file. If data is ever lost
or corrupted, the admin (or developer) restores manually:

1. **Stop and assess.** Note what is missing/wrong and when it
   happened. Take a fresh backup of the current (damaged) state first,
   so nothing else is lost.
2. Open the **Supabase dashboard** for the project → **Table Editor**
   to inspect tables, or **SQL Editor** to run queries.
3. For a small fix (a few rows), correct the rows directly in the
   Table Editor using the values from the backup JSON/CSV.
4. For a large restore, insert rows from the backup in dependency
   order — the bundle's table order already follows it:
   `academic_years → classes → sections → subjects →
   subject_assignments → students → teachers → …` (finance, exams,
   payroll after the people they reference). IDs in the backup are the
   original UUIDs, so foreign keys line up if rows are re-inserted
   with their original `id` values. Use `insert … on conflict (id) do
   nothing` (or `do update`) so re-running a step is safe.
   The CSVs can also be imported via Table Editor → **Insert → Import
   data from CSV**, table by table, in the same order.
5. Verify in the app: student/teacher counts, fee dues, recent
   attendance. Then create a new backup.

If the whole Supabase project were lost, the schema would first be
recreated from the SQL files in `supabase/` (schema snapshot + phase
files, in order), then the data restored as above, then login accounts
recreated in the app.

## Urdu summary (خلاصہ)

بیک اپ ایپ کے اندر سے بنتا ہے (صرف Admin): ایک JSON فائل میں تمام ڈیٹا،
اور ہر ٹیبل کی الگ CSV بھی مل سکتی ہے۔ فائل میں ذاتی ڈیٹا ہوتا ہے، اسے
محفوظ اور خفیہ رکھیں۔ بحالی خودکار نہیں ہے — ضرورت پڑنے پر منتظم
Supabase ڈیش بورڈ سے دستی طور پر ڈیٹا بحال کرتا ہے، تاکہ غلطی سے زندہ
ڈیٹا خراب نہ ہو۔
