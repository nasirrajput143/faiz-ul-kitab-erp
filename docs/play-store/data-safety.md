# Google Play Data Safety — answers for Faiz-ul-Kitab ERP

Use these answers in Play Console → App content → Data safety.
They describe the app as built today, with push notifications and
crash reporting **off** (the default build). If a release is built
with `PUSH_ENABLED=true` or a `SENTRY_DSN`, update the two marked
rows before submitting that release.

## Overview answers

| Question | Answer |
|---|---|
| Does your app collect or share any of the required user data types? | **Yes** (collects; sharing only with processors below) |
| Is all user data encrypted in transit? | **Yes** (HTTPS/TLS to Supabase) |
| Do you provide a way for users to request data deletion? | **Yes** — via the institution administrator (see privacy policy). Play also asks for a deletion URL/instructions; point it at the privacy policy page, which explains the admin route. |
| Has your app been independently validated against a global security standard? | No |
| Committed to Play Families Policy? | Only if target audience includes children — see release-checklist.md decision. |

## Data types collected

"Collected" = sent off the device to the institution's Supabase
project. "Shared" = transferred to a third party other than a
service provider acting for the institution. On that basis nothing
below is "shared" in the default build: Supabase is the
institution's own backend/processor, and WhatsApp reminders are
user-initiated click-to-chat (the staff member sends the message
themselves), which Play treats as user-directed sharing — declare
it if the form's wording requires, with purpose "app functionality".

| Play data type | Collected | Shared | Required / optional | Purpose | Notes |
|---|---|---|---|---|---|
| Personal info → Name | Yes | No | Required | App functionality | Student/teacher/guardian names entered by staff |
| Personal info → Email address | Yes | No | Required | Account management | Login accounts created by admin |
| Personal info → Phone number | Yes | No | Optional | App functionality | Guardian/staff contact numbers |
| Personal info → Address | Yes | No | Optional | App functionality | Student/teacher address if entered |
| Personal info → Other info | Yes | No | Optional | App functionality | Date of birth, roll/employee numbers, class, guardian relation, B-Form/CNIC if the institution enters them |
| Photos and videos → Photos | Yes | No | Optional | App functionality | Student/teacher profile photos; private bucket, role-restricted |
| Financial info → Other financial info | Yes | No | Required | App functionality | Fee vouchers/payments, concessions, donations, expenses, payroll/salary. **No** payment-card or bank credentials are collected by the app (fees are recorded, not charged in-app) |
| App activity → Other actions | Yes | No | Required | App functionality / fraud prevention | Audit log: which account performed an action and when (admin/principal visible only) |
| Device or other IDs | **Only if push enabled** | With Google (FCM) if push enabled | Optional | App functionality | FCM device token in `device_tokens`. Default build: **No** |
| App info and performance → Crash logs | **Only if Sentry enabled** | With Sentry if enabled | Optional | App functionality (bug fixing) | Default build: **No**. No diagnostics/analytics otherwise |
| Location | No | No | — | — | Never requested |
| Contacts, calendar, SMS, call logs | No | No | — | — | Never accessed |
| Health, messages, audio, files | No | No | — | — | Exam/attendance/Hifz records are institutional records entered by staff, covered under "Other info" above |

## Security practices (form checkboxes)

- Data encrypted in transit: **Yes**.
- Users can request data deletion: **Yes** (institution admin route,
  described in the privacy policy).
- Data collection is required for core functionality; photos and
  contact details are optional fields the institution may leave
  blank.

## Honesty notes for whoever fills the form

- Do not claim "no data collected": this is a database app, and
  Play reviewers will see a login + records system.
- The reviewer will need a **test account** (App access section)
  because there is no public sign-up — prepare one with sample data,
  never real student data. See release-checklist.md.
- If the target audience is declared to include children, the
  Families policy applies and every SDK (including Firebase/Sentry,
  if enabled) must be Families-compliant. The recommended
  declaration is staff/parents (adults); see the checklist.
