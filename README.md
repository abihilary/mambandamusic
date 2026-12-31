# Mambanda Music

Stream, buy and release music from Cameroon, book shows, and get paid in FCFA.

The app is still a demo: no server, real payments or real accounts yet.

## Run it

Use Flutter 3.47 (the version in `.github/workflows/checks.yml`).

```bash
flutter pub get
flutter run
```

Before pushing, run `flutter analyze` and `flutter test`. Every pull request runs
both, and builds Android, iPhone and web.

## Where things are

| Folder | What it holds |
|---|---|
| `lib/features` | One folder per screen |
| `lib/state/store.dart` | App start, sign-in and the assembled store |
| `lib/state/areas` | Cart, wallet, library, events and so on, one file each |
| `lib/data/repositories` | Where data comes from. The server plugs in here |
| `test` | Tests. Skipped ones are known faults, marked with the stage that fixes them |

## Release signing (Android)

Copy `android/key.properties.example` to `android/key.properties` and fill it in.
Without it, release builds use the debug key and must not be given to users.
Never commit the key or its passwords.
