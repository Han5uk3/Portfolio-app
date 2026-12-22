# Portfolio stats app

Flutter (Android only) app for keeping an eye on adnanyousuf.pages.dev. Two tabs:

- Visitors - who came to the site, from where, on what device, how far they scrolled, what they clicked. Tap a visit for the full timeline.
- Requests - submissions from the Hire me form. Unread badge + push notification for new ones. Swipe right to archive, left to star, long-press for status. Each request has a private note, status history and the sender's local time.

Data comes from the stats worker (see `stats-worker/README.md` in the Portfolio repo). The last response is cached on the phone so it opens instantly and works offline. It only refreshes on launch or pull-to-refresh.

Visitors are anonymous, no names or IPs, just area/device/network.

## Setup

Deploy the stats worker first.

```bash
cp .env.example .env   # fill in worker URL, STATS_KEY, firebase values
flutter pub get
flutter analyze
flutter test
```

The app reads `.env` at build time so always pass it:

```bash
flutter run --dart-define-from-file=.env
flutter build apk --release --dart-define-from-file=.env
```

The VS Code launch configs already do this. Without `.env` the app still opens but shows a "no server settings" message.

Icons are already generated. Only run `dart run flutter_launcher_icons` if `assets/icon/` changes.

## Push notifications

Optional, everything else works without it.

1. `dart pub global activate flutterfire_cli`
2. `flutterfire configure --platforms=android` and pick the Firebase project. This writes `android/app/google-services.json` (ignored) and overwrites `lib/firebase_options.dart`. Copy the values from that file into `.env` (`FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_PROJECT_ID`, `FIREBASE_STORAGE_BUCKET`) and then `git checkout lib/firebase_options.dart` so the keys don't get committed.
3. Add `FIREBASE_SERVICE_ACCOUNT` as a secret on the worker.
4. In the app: Requests tab -> gear icon -> Send a test notification.

Package name is `com.hansuke.portfolio`, the Firebase Android app has to match.

Debug builds have a "Load sample requests" option in the settings sheet. Samples stay in memory and never hit the worker.

## Keys

`.env` and `google-services.json` are gitignored. `STATS_KEY` is the important one, anyone with it can read the stats and the hiring requests. If it leaks, change it on Cloudflare and in `.env` and rebuild.

## Not counting my own visits

"Don't count my visits" in the app opens the site with `?notrack=1` in the phone browser. On desktop open `https://adnanyousuf.pages.dev/?notrack=1` once per browser. `?notrack=0` undoes it.
