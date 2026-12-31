# Mambanda Music

Stream, buy and release music from Cameroon, book shows, and get paid in FCFA.

Music, shows, featured items and prices come from the live catalogue, managed in the
admin panel. People sign in with their Mambanda account, and their
likes, follows, playlists and artist profile are saved to it. Buying, tickets and artist earnings are still simulated.

## Run it

Use Flutter 3.50 (the version in `.github/workflows/checks.yml`).

```bash
flutter pub get
flutter run
```

To show the app with invented music and no server, add `--dart-define=MUSIC_DEMO=true`.

Before pushing, run `flutter analyze` and `flutter test`. Every pull request runs
both, and builds Android, iPhone and web.

## Where things are

| Folder | What it holds |
|---|---|
| `lib/features` | One folder per screen |
| `lib/state/store.dart` | App start, sign-in and the assembled store |
| `lib/data/repositories/live_account_repository.dart` | Accounts and libraries on the server |
| `lib/state/areas` | Cart, wallet, library, events and so on, one file each |
| `lib/data/repositories` | Where data comes from. The server plugs in here |
| `test` | Tests. Skipped ones are known faults, marked with the stage that fixes them |

## Release signing (Android)

Copy `android/key.properties.example` to `android/key.properties` and fill it in.
Without it, release builds use the debug key and must not be given to users.
Never commit the key or its passwords.
