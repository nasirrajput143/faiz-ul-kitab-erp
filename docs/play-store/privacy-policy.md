# Privacy Policy — Faiz-ul-Kitab ERP

_Last updated: [DATE — fill in before publishing]_

Faiz-ul-Kitab ERP ("the app") is an administration system for a
madrasa / school ("the institution"). It is used by the institution's
staff, and by parents/students the institution gives an account to.
There is no public sign-up: every account is created by the
institution's administrator.

> **اردو خلاصہ:** یہ ایپ مدرسے/اسکول کے انتظام کے لیے ہے۔ تمام ڈیٹا
> ادارے کے اپنے Supabase پروجیکٹ میں محفوظ ہوتا ہے۔ ایپ میں کوئی
> اشتہار، ٹریکنگ یا اینالیٹکس نہیں ہے۔ تصاویر نجی (private) اسٹوریج
> میں رہتی ہیں اور صرف اجازت یافتہ صارفین دیکھ سکتے ہیں۔ پش اطلاعات
> اور کریش رپورٹنگ صرف اسی صورت میں فعال ہوتی ہیں جب ادارہ خود انہیں
> آن کرے۔ ڈیٹا حذف کروانے کے لیے ادارے کے منتظم سے رابطہ کریں۔

## Who controls the data

The institution using the app is the data controller. All records
are stored in **the institution's own Supabase project** (a hosted
PostgreSQL database + storage, in the region the institution chose
when creating the project). The app developer does not receive,
host, or have access to the institution's data.

## What data the app stores

Only what the institution enters to run itself, for example:

- Student and teacher records: name, roll/employee number, class,
  guardian name and phone, date of birth, address, and similar
  admission/employment details.
- Profile photos of students/teachers, if the institution uploads
  them. Photos are kept in a **private** storage bucket and are only
  visible to signed-in users whose role allows it; they are not
  public links.
- Attendance, exam marks and results, Hifz progress, diary entries,
  notices, and timetable.
- Fee vouchers and payments, concessions, expenses, donations, and
  payroll (salary) records. Salary data is restricted to
  admin/principal roles.
- Login accounts (email + role) created by the administrator, and
  links between parent accounts and their children.
- An audit log of important actions (who did what, when), visible
  only to admin/principal.

## What the app does NOT do

- **No advertising.** No ad networks, no ad identifiers.
- **No tracking or analytics.** No usage analytics SDKs, no
  behavioural profiling, no selling or renting of data.
- **No public registration** and no social features.

## Optional features (only if the institution enables them)

- **Push notifications** (off by default): if enabled, the app
  registers a Firebase Cloud Messaging device token for your account
  so the institution can send notices/reminders. The token is stored
  in the institution's database and used only for those messages.
  See `docs/PUSH_SETUP.md`.
- **Crash reporting** (off by default): if enabled, crash reports
  (error type, stack trace, app version, device model/OS) are sent
  to Sentry so bugs can be fixed. Personal identity is not attached
  by default.

## Sharing with other services

Data is not shared with third parties except the service providers
needed to run the app, acting on the institution's behalf:

- **Supabase** — database, authentication, and private file storage.
- **Google Firebase (FCM)** — only if push notifications are enabled,
  to deliver notifications.
- **Sentry** — only if crash reporting is enabled.
- **WhatsApp** — fee reminders use click-to-chat links: when a staff
  member taps "remind", WhatsApp opens with the parent's number and a
  pre-written message, and the staff member presses send themselves.
  Nothing is sent automatically.

## Security

Connections to Supabase use HTTPS/TLS. Access is controlled by
role-based row-level security in the database (for example, parents
can only see their own children's records, and only admin/principal
can see salary and audit data). Passwords are handled by Supabase
Auth and are never stored in the app's database tables.

## Retention and deletion

Records are kept while the institution needs them for its
administration. To view, correct, or **delete** personal data,
contact the institution's administrator — they control the database
and can delete records and login accounts. Uninstalling the app does
not delete the institution's records.

## Children

The app is an institutional administration tool. Student records
(including minors') are entered and controlled by the institution,
and any student/parent login is created by the institution with the
guardian's knowledge. The app does not collect data directly from
children for advertising or profiling of any kind.

## Contact

Institution / privacy contact: **[NAME, EMAIL, PHONE — fill in
before publishing]**

If this policy changes, the updated version will be published at the
same address with a new date above.
