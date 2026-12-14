# Play Store Release Checklist — Faiz-ul-Kitab ERP

Everything needed to publish, in order. Nothing here has been done
yet; this is preparation only (Phase 7g).

## 1. Developer account

- [ ] Create a Google Play developer account at
      <https://play.google.com/console> — **US$25 one-time fee**.
      Decide personal vs organization account first: an organization
      account needs a D-U-N-S number but skips the closed-testing
      requirement below and shows the institution name.
- [ ] Complete identity verification (government ID; can take days).
- [ ] **New personal accounts** must run a closed test with at least
      **12 testers opted in for 14 continuous days** before they can
      apply for production access. Plan the timeline around this;
      recruit testers (staff/parents) early.

## 2. Signing key — do not lose it

- [ ] The release keystore and its passwords live outside GitHub
      (see the signing folder / `SIGNING-KEY-INFO.txt` given to the
      owner). **Every future update must be signed with this same
      key.** If it is lost, the Play listing can never be updated
      again (a new listing with a new package name would be needed).
- [ ] Keep at least two backups (e.g. owner's phone + a USB/cloud
      copy only the owner controls). Never commit the keystore or
      passwords to GitHub, never send them in chat.
- [ ] Enrol in Play App Signing when uploading the first bundle
      (Google then holds the final signing key and the upload key
      can be reset if lost — strongly recommended).

## 3. Build the release bundle (AAB)

- [ ] Restore binary assets first (fonts + icons are not in GitHub):
      download the Amiri TTFs and run
      `python3 tool/generate_app_icon.py` — see `assets/README.md`.
- [ ] Bump `version:` in `pubspec.yaml` (versionName + versionCode
      must increase for every upload).
- [ ] Decide build flags: default build has push and crash
      reporting **off**. Only add `--dart-define=PUSH_ENABLED=true`
      after completing `docs/PUSH_SETUP.md`, and
      `--dart-define=SENTRY_DSN=...` only with a real Sentry project;
      either change also means updating the Data safety form.
- [ ] Build: `flutter build appbundle --release`
      (signed with the release key via `android/key.properties`).
- [ ] Install the same-version APK on a real phone and smoke-test:
      login per role, fee collection, receipt PDF, results.

## 4. Store listing assets

- [ ] App icon: 512 × 512 PNG (`assets/icon/app_icon_512.png`).
- [ ] Feature graphic: 1024 × 500 PNG/JPG (not yet made — design
      task; deep green + gold, app name in Urdu/English).
- [ ] Phone screenshots: minimum 2, prepare 6–8, e.g.
      1. Dashboard
      2. Student list / profile
      3. Attendance marking
      4. Fee collection + Urdu receipt
      5. Hifz progress
      6. Exam results / report card
      7. Parent portal
      8. Donations / payroll (admin view)
      Use **sample data only** — never real students' names/photos.
- [ ] Title / short / full description: `store-listing.md`.
- [ ] Privacy policy hosted at a public URL (fill in date + contact
      in `privacy-policy.md` first, then publish it, e.g. GitHub
      Pages or the institution website) and pasted into Play Console.

## 5. App content declarations

- [ ] **Privacy policy URL** (above).
- [ ] **App access:** the app requires login and has no public
      sign-up, so give Google's reviewers a working **test account**
      (admin role, sample data) with instructions. Without this the
      review fails.
- [ ] **Ads:** No, the app contains no ads.
- [ ] **Content rating:** complete the questionnaire honestly —
      expected result: Everyone / PEGI 3 (no violence, no user
      content sharing, no purchases). Note the app contains
      institutional records and login-restricted content.
- [ ] **Target audience:** decide and declare honestly. Recommended:
      **adults (staff and parents)** — the app is an administration
      tool, not designed for children. ⚠️ A student login exists;
      if you declare under-13s in the audience, the Families policy
      applies (extra SDK and data rules). Do not declare children
      just because student records exist — records about children
      entered by the institution are covered in the privacy policy.
- [ ] **Data safety form:** answers in `data-safety.md`.
- [ ] **Government / financial / health declarations:** No — fees
      are recorded in the app, not charged through it; there are no
      in-app purchases or payment processing.

## 6. Release

- [ ] Upload the AAB to **Internal testing** first; install from
      Play on a phone and re-run the smoke test.
- [ ] Closed testing (12 testers / 14 days if a new personal
      account), fix crashes, then apply for production.
- [ ] Production release: staged rollout (e.g. 20% → 100%) with
      release notes in Urdu + English.
- [ ] After launch: keep the keystore backups, watch Play Console
      vitals, and bump versionCode for every update.

## Costs summary

| Item | Cost |
|---|---|
| Play developer account | US$25 one-time |
| Firebase (push, if enabled) | Free tier |
| Sentry (crash reporting, if enabled) | Free tier |
| Supabase | Institution's existing project (free tier may suffice) |
