# Mambanda Music

Stream, buy and release music from Cameroon, book shows, and get paid in FCFA.

Music, shows, featured items and prices come from the live catalogue, managed in the
admin panel. People sign in with their Mambanda account, and their
likes, follows, playlists and artist profile are saved to it. Approved artists upload
their own releases, which staff check before they go live. Music plays with the phone
locked. Tickets are paid for with MTN MoMo or Orange Money through Fapshi, scanned at the
door with the app, and the organiser withdraws the money from the Studio.

## What is switched off

| What | Where it works | Why |
|---|---|---|
| Selling songs, albums, Premium, tips and paid online shows | `--dart-define=MUSIC_DIGITAL=true` | Google Play allows these only through its own billing. **Never use it in a Play upload** |
| Boost, distribution, rights, Reels | The demo only | Still simulated |

## Run it

Use Flutter 3.50 (the version in `.github/workflows/checks.yml`).

```bash
flutter pub get
flutter run
```

To show the app with invented music and no server, add `--dart-define=MUSIC_DEMO=true`.

Before pushing, run `flutter analyze` and `flutter test`. Every pull request runs
both, and builds Android, iPhone and web.

To try accounts, uploads and plays without the live server, start the local one in the
admin panel's repository (its README says how), then add
`--dart-define=MUSIC_SERVER=http://127.0.0.1:8794 --dart-define=MUSIC_SITE=http://127.0.0.1:8794`.
`test/local_server_test.dart` runs two whole journeys against it with the same two settings: from upload to
a counted play, and from a new show to a ticket sold, scanned and paid out.

## Where things are

| Folder | What it holds |
|---|---|
| `lib/features` | One folder per screen |
| `lib/state/store.dart` | App start, sign-in and the assembled store |
| `lib/data/repositories/live_account_repository.dart` | Accounts and libraries on the server |
| `lib/data/repositories/studio_repository.dart` | An artist's releases and resumable uploads |
| `lib/data/repositories/live_shop_repository.dart` | Orders, tickets, the door, wallet and reports |
| `lib/state/player_service.dart`, `lock_screen.dart` | Playing, counting plays, lock-screen controls |
| `lib/state/areas` | Cart, wallet, library, shows and so on, one file each |
| `lib/data/repositories` | Where data comes from. The server plugs in here |
| `test` | Tests. The two that are skipped need the local server |

## Release signing (Android)

Copy `android/key.properties.example` to `android/key.properties` and fill it in.
Without it, release builds use the debug key and must not be given to users.
Never commit the key or its passwords.

For Google Play, raise the number after `+` in `pubspec.yaml`, then build with no extra settings:

```bash
flutter build appbundle
```
