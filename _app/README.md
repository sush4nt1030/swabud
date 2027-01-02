# SWABUD Android app

The native SWABUD app for Android, built with Flutter. It draws its own screens; it does
not wrap the website, and nothing in it opens a browser.

## Where the data comes from

- **Listings** come from `https://www.swabud.tech/api/app.json`, written by
  `_source/build.py` with the rest of the site. The app shows the copy saved on the phone at
  once, then refreshes it whenever the phone is online, so it works offline too.
  `assets/data/app.json` is the copy built into the app for the very first launch.
- **Accounts, profiles and the saved list** use the same Supabase project as the website
  (`lib/data/account.dart`, `lib/data/saved.dart`), so a student sees the same account in both.
- **Statuses and countdowns** are worked out in Nepal time (`lib/data/status.dart`), the same
  way as `assets/js/` on the site. Nepali dates use the table in `lib/data/nepali_date.dart`.
- **Privacy, terms and how we verify** are in the same feed (`pages` in `app.json`) and show as
  native screens (`lib/ui/info.dart`).
- **Official links** (applying, organizers) open inside the app in `lib/ui/web.dart`. Its menu
  has "Open in Chrome" for the rare page that needs it.
- **Reports, contact and deletion requests** are sent from the app to the SWABUD inbox the same
  way as the website's forms (`lib/data/inbox.dart`). If sending fails, the email app is offered.
- **Suggestions** go into the Supabase `submissions` table, the same as the website.
- **Deadline reminders** are scheduled on the phone (`lib/data/reminders.dart`): 3 days and
  1 day before a saved opportunity closes, and on its last morning, at 9 AM Nepal time.

## Build

Needs Flutter 3.50 or newer and the Android SDK (compile SDK 37).

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter build appbundle --release
```

Release builds are signed with the SWABUD upload key when `android/key.properties` exists.
That file is never committed. It holds three lines:

```
storeFile=/path/to/swabud-upload.keystore
keyAlias=swabud-upload
passwordFile=/path/to/a/private/file/holding/the/password
```

The app ID is `tech.swabud.app`. Raise `version` in `pubspec.yaml` (the number after `+`
is the Play version code) before each Play upload.

## Google sign-in

The app uses the phone's own Google account picker (Credential Manager through
`google_sign_in`), then signs in to Supabase with the Google ID token. Nothing opens in a
browser. It needs:

1. An **Android** OAuth client in the same Google Cloud project as the website's web client,
   with package name `tech.swabud.app` and the SHA-1 of the upload key. Add the SHA-1 of the
   Play app-signing key as well once Play Console shows it.
2. `APP_GOOGLE_READY = True` in `_source/build.py`. The feed then carries the web client ID
   (`app.google_client_id`) and the app shows "Continue with Google". Until then the button is
   hidden and email sign-in is used. No new app build is needed to turn it on.
