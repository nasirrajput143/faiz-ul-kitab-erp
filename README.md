# Faiz-ul-Kitab ERP (فیض الکتاب)

A Flutter ERP app for a madrasa / school, backed by Supabase
(Postgres + Auth + Row Level Security). Android-first; the same codebase
also builds for web/desktop. Package: `com.faizulkitab.erp`.

## What it does

Role-based access for **admin, principal, accountant, teacher, parent,
student** (role read from `public.profiles`; every table is fenced by
RLS policies, so the database — not just the UI — enforces who sees
what). Modules include:

- Students & teachers (admission/onboarding, profiles, unique roll
  numbers / employee IDs)
- Attendance, academic diary, exam results & report cards, Hifz records
- Fees: vouchers, collection (overpayment blocked), dues, WhatsApp
  click-to-chat fee reminders to guardians, fee receipt PDFs
- Finance ledger (income/expense), dashboard, reports, CSV exports
- Notices with audience targeting (All / Students / Teachers / Parents /
  Accountant), timetable
- Parent portal (multi-child via `parent_links`), student & teacher
  portals
- Admin user-account management (create logins from inside the app)

Errors shown to staff are friendly Urdu-first messages
(`lib/core/errors/friendly_error.dart`); raw backend errors never reach
the UI.

## Project layout

```
lib/
  core/            config, router, theme, export (PDF/CSV), errors,
                   validation, utils (PKR formatting, phone/WhatsApp)
  features/        one folder per module (data / domain / presentation)
supabase/          SQL files run manually in the Supabase SQL Editor
assets/            Amiri font (Urdu PDFs) + app icon — see assets/README.md
android/           Android project (signing via key.properties, see below)
test/              unit/widget tests
```

## Setup (development)

1. Install Flutter (stable) and run:
   ```
   flutter pub get
   ```
2. Supabase connection: the project URL and publishable anon key live in
   `lib/core/config/app_config.dart`. The anon key is safe to ship in
   the app **only because RLS is enabled on every table** — never put a
   service-role key or database password in the app, this repo, or chat.
3. Database: run the SQL files in the Supabase Dashboard **SQL Editor**
   in the order below (details and safety checks in
   [`supabase/README.md`](supabase/README.md)).
4. Run the app:
   ```
   flutter run
   ```
5. Tests / analysis:
   ```
   flutter analyze
   flutter test
   ```

## Database SQL run order

All files are idempotent (safe to re-run) and are applied manually by
the project owner in the Supabase SQL Editor. No database password or
service-role key is stored in this repository.

| # | File | Purpose |
|---|------|---------|
| 1 | `supabase/phase1_missing_tables.sql` | Creates `student_diaries`, `exam_results`, `notices`, `timetable_entries` |
| 2 | `supabase/phase1_rls_policies.sql` | Role-based RLS policies on all app tables (+ grants) |
| 3 | `supabase/phase3_parent_links.sql` | `parent_links` (parent ↔ many children), `hifz_records.teacher_remarks` |
| 4 | `supabase/fix_table_grants.sql` | Table-level grants for `authenticated` (repairs pre-grant setups; harmless to re-run) |
| 5 | `supabase/phase5_trust_foundation.sql` | Unique roll numbers / employee IDs, notice audience enforced by RLS, teacher ownership (`created_by`) on attendance/diary/results/Hifz |

Before step 2, confirm your own login exists in `public.profiles` with
role `admin` (see `supabase/README.md`), otherwise the RLS rules could
lock you out. Before step 5, fix any duplicate roll numbers / employee
IDs — the file stops with a clear message listing them and applies
nothing until they are fixed.

`supabase/schema_snapshot.sql` is documentation only (shape of the
original 8 tables) — do **not** run it on the live database.

The app degrades gracefully before a phase's SQL has run (features show
a setup notice instead of crashing or showing demo data); there is no
demo/mock fallback anywhere.

## Build & signing (Android)

```
flutter build apk --release
flutter build appbundle --release
```

Release signing reads `android/key.properties` (keystore path, alias
and passwords) **only if that file exists**; it is gitignored and must
never be committed, along with the `.keystore`/`.jks` file itself and
its passwords. Keep the original keystore backed up safely outside the
repo: every future update must be signed with the **same** key, or
Android will refuse to install it over the existing app (users would
have to uninstall first). No signing secrets are recorded in this
repository or its documentation.

## Binary assets limitation

Launcher icons and the Amiri font TTFs are binary files that could not
be pushed to GitHub through the connector used to build this project
(it pushes UTF-8 text only). They exist in the built APK and locally;
to restore them in a fresh clone follow
[`assets/README.md`](assets/README.md) (download the Amiri TTFs from
Google Fonts, then regenerate icons with `tool/generate_app_icon.py`).
Without them the app still builds, but Urdu PDF text and the launcher
icon will be missing.
