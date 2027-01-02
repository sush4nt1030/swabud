# SWABUD Android app

The native SWABUD app for Android, built with Flutter. It draws its own screens; it does
not wrap the website.

## Where the data comes from

- **Listings** come from `https://www.swabud.tech/api/app.json`, written by
  `_source/build.py` with the rest of the site. The app shows the copy saved on the phone at
  once, then refreshes it whenever the phone is online, so it works offline too.
  `assets/data/app.json` is the copy built into the app for the very first launch.
- **Accounts, profiles and the saved list** use the same Supabase project as the website
  (`lib/data/account.dart`, `lib/data/saved.dart`), so a student sees the same account in both.
- **Statuses and countdowns** are worked out in Nepal time (`lib/data/status.dart`), the same
  way as `assets/js/` on the site. Nepali dates use the table in `lib/data/nepali_date.dart`.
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

Supabase must allow the redirect `tech.swabud.app://login-callback`
(Authentication > URL Configuration > Redirect URLs). Email sign-in works without it.
