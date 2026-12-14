# Push Notifications Setup (Phase 7f)

Push is **prepared but switched off**. The app already contains the
push code (`lib/core/push/`), the `device_tokens` table SQL, and a
send-push Edge Function template — but nothing activates until every
step below is done and the app is rebuilt with
`--dart-define=PUSH_ENABLED=true`. Until then the app cannot crash
because of push, and Settings shows "not set up yet".

Firebase Cloud Messaging (FCM) is free for this use. You need a
Google account; no credit card.

> **اردو خلاصہ:** پش اطلاعات کے لیے مفت Firebase پروجیکٹ بنائیں،
> Android ایپ (`com.faizulkitab.erp`) شامل کر کے `google-services.json`
> ڈاؤن لوڈ کریں اور `android/app/` میں رکھیں، نیچے دی گئی Gradle
> لائنیں شامل کریں، پھر ایپ کو `PUSH_ENABLED=true` کے ساتھ دوبارہ
> بنائیں۔ اس کے بعد Supabase میں Edge Function لگائیں اور اس کے
> secrets مقرر کریں۔ مکمل مراحل نیچے انگریزی میں ہیں؛ ہر مرحلہ
> موبائل/کمپیوٹر سے ہو سکتا ہے، مگر ایپ دوبارہ بنانا (build) کمپیوٹر
> سے ہوگا۔

---

## Step 1 — Run the database part (if not already done)

In the Supabase Dashboard → SQL Editor, run the Phase 7 SQL file
(it contains `supabase/phase7_parts/c_audit_push.sql`, which creates
`device_tokens` and `audit_logs`). Without this, tokens have nowhere
to be saved (the app stays silent about it).

## Step 2 — Create a free Firebase project

1. Go to <https://console.firebase.google.com> and sign in with the
   institution's Google account.
2. **Add project** → name it e.g. `Faiz-ul-Kitab` → Continue.
3. Google Analytics is optional — you may disable it (the app does
   not use analytics). Create the project.

## Step 3 — Add the Android app and download google-services.json

1. In the project overview, click the **Android** icon ("Add app").
2. **Android package name:** `com.faizulkitab.erp`
   (exactly this — it must match `applicationId` in
   `android/app/build.gradle`).
3. App nickname (optional): `Faiz-ul-Kitab ERP`. Skip the SHA-1 field
   (not needed for FCM).
4. **Register app**, then **Download google-services.json**.
5. Put the file at `android/app/google-services.json` in this repo.

`google-services.json` is **not a password** — it identifies the
Firebase project to the app — but still do not post it publicly.
The real secret is the service-account key in Step 6; that one must
never go into GitHub or chat.

## Step 4 — Apply the Gradle plugin lines

These are **not** in the project yet (adding them before
`google-services.json` exists would break every build). Add exactly:

In `android/settings.gradle`, inside the existing `plugins { ... }`
block, add one line:

```groovy
plugins {
    id "dev.flutter.flutter-plugin-loader" version "1.0.0"
    id "com.android.application" version "9.3.1" apply false
    id "org.jetbrains.kotlin.android" version "2.4.20" apply false
    id "com.google.gms.google-services" version "4.4.2" apply false
}
```

In `android/app/build.gradle`, inside the existing `plugins { ... }`
block, add one line:

```groovy
plugins {
    id "com.android.application"
    id "kotlin-android"
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id "dev.flutter.flutter-gradle-plugin"
    id "com.google.gms.google-services"
}
```

No other Gradle changes are needed. `firebase_core` and
`firebase_messaging` are already in `pubspec.yaml`.

## Step 5 — Build with push enabled

```bash
flutter build apk --release --dart-define=PUSH_ENABLED=true
# or for the Play Store bundle:
flutter build appbundle --release --dart-define=PUSH_ENABLED=true
```

Install this build on a phone, sign in, and accept the notification
permission prompt. Settings should now show
"پش اطلاعات فعال ہیں / Push notifications are enabled", and a row
should appear in Supabase → Table Editor → `device_tokens`.

A build **without** `--dart-define=PUSH_ENABLED=true` behaves exactly
like today's release: no Firebase initialization, no permission
prompt, Settings shows "not set up yet".

## Step 6 — Deploy the send-push Edge Function + secrets

The template is `supabase/functions/send-push/index.ts`. It is **not
deployed** yet. With the Supabase CLI:

```bash
supabase functions deploy send-push
```

Then set its secrets (Supabase Dashboard → Edge Functions →
`send-push` → Secrets, or `supabase secrets set ...`):

| Secret | Value |
|---|---|
| `FCM_SERVICE_ACCOUNT_JSON` | Whole JSON from Firebase Console → Project settings (gear) → **Service accounts** → **Generate new private key**. This is a real secret: dashboard only, never GitHub/chat. |
| `PUSH_TRIGGER_SECRET` | A long random string you invent. Callers must send it as the `x-push-secret` header. |
| `FCM_PROJECT_ID` | Optional; only if it differs from the JSON's `project_id`. |

`SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` are provided to Edge
Functions automatically.

## Step 7 — Test

Send a test notice to all parents (replace placeholders):

```bash
curl -X POST "https://<PROJECT-REF>.supabase.co/functions/v1/send-push" \
  -H "Content-Type: application/json" \
  -H "x-push-secret: <PUSH_TRIGGER_SECRET>" \
  -d '{"type":"notice","roles":["parent"]}'
```

Expected response: `{"sent":1,"failed":0,"pruned_tokens":0}` (numbers
vary). Supported `type` values, each with a default Urdu+English
message you can override with `title`/`body`:

- `notice` — new notice published
- `fee_due` — fee reminder
- `result` — exam results published
- `leave_decision` — leave request decided

Audience is `user_ids` (specific users) and/or `roles`
(`admin`, `principal`, `accountant`, `teacher`, `parent`, `student`).

What to verify on the phone:

1. App in background/closed → the notification appears in the tray.
2. App open in foreground → an in-app banner appears at the top
   (foreground messages are shown by the app itself; there is no
   `flutter_local_notifications` dependency).
3. Wrong `x-push-secret` → `401 Unauthorized`, nothing sent.

## iOS note (brief)

iOS needs an Apple Developer account ($99/year), an APNs key uploaded
to Firebase (Project settings → Cloud Messaging → Apple app
configuration), the iOS app registered in Firebase with
`GoogleService-Info.plist` added to `ios/Runner/`, and the Push
Notifications + Background Modes capabilities in Xcode. The Dart code
already works for iOS once that is done; Android-first is the current
plan, so this is deferred.

## Turning it off again

Build without `--dart-define=PUSH_ENABLED=true`. The app then never
initializes Firebase. Existing `device_tokens` rows simply go stale;
the Edge Function prunes tokens FCM reports as unregistered.
