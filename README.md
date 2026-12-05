# Patti Circle — Flutter Android App (APK)

Dealer-model Teen Patti app like real423 / 3 Patti Circle, rebuilt from
scratch — **no Play Store, no in-app purchase, no deposit, no withdraw**.
Coins move **only by transfer**. Admin issues coins to Dealers wholesale
(offline payment), Dealers sell retail to Players, Players play, and a
**5% board fee** returns coins to the Admin pool.

This app is the native Android client for the backend in
`../patti-dealer-mvp-step1/` (Node.js + Express + SQLite). The app calls
that server's API — it contains no game logic of its own; the server
decides cards, winners and payouts.

## Screens

| Screen | Status |
|---|---|
| Splash (gold logo + loading) → Login / Register / Guest | ✅ |
| Lobby: dark + gold, 17 game tiles, bottom nav | ✅ |
| Teen Patti table: green felt oval, 6 seats, Seen/Blind badges, pot + chips, Chaal/Pack/Show, winner overlay | ✅ vs bots |
| Dragon VS Tiger board: red Dragon vs blue Tiger, Tie 8:1, chip picker 10/50/100/500, history strip | ✅ |
| Andar Bahar board: middle card, red Andar vs blue Bahar, cards dealt one by one | ✅ |
| Wallet (transferable vs bonus), Transfer (live limits), Referral, Profile, Daily Bonus | ✅ |
| Crash, Aviator, Slots, Fishing Joy, etc. | ⏳ Coming Soon (tiles shown, not playable) |
| Multiplayer Teen Patti room (real players) | ⏳ Not yet — bots only |
| bKash / Nagad / any payment gateway | ❌ Not in this app by design (payments are offline) |

All artwork is original Flutter widgets/gradients — no real423 art, no
copied images.

## Run it (developer)

```bash
# 1. Start the backend (from ../patti-dealer-mvp-step1)
npm install
npm start          # listens on http://localhost:3000

# 2. Run the app (emulator, or a phone with USB debugging)
flutter pub get
flutter run
```

## Server URL — important for a real phone

The app talks to the backend over plain HTTP. The default server URL is
`http://10.0.2.2:3000` (Android emulator → host PC's localhost).

On a **real phone**, open the app → Profile → **Server URL** and set it to
your computer's LAN address, e.g. `http://192.168.1.5:3000` (phone and
computer on the same Wi-Fi). The app stores the URL and token on-device.
`AndroidManifest.xml` allows cleartext HTTP (`usesCleartextTraffic`)
because this is a local/LAN server.

Seed logins (backend seeds these on first run):

| Who | Login | Password |
|---|---|---|
| Super admin | `admin` | `admin123` |
| Dealer | `rahim_dealer` | `dealer123` |
| Player | `player1` | `player123` |

## Build the APK (no computer needed by the user)

Push this folder to a GitHub repo. The workflow in
`.github/workflows/build-apk.yml` runs `flutter build apk --release` on
every push to `main` and uploads the APK as a build artifact:

1. GitHub repo → **Actions** tab → open the latest run
2. Download the **`patti-circle-apk`** artifact (a zip containing
   `app-release.apk`)
3. Send the APK to the phone, open it, allow **Install unknown apps**,
   install, open the app, set the Server URL in Profile.

The release APK is signed with the debug key (Flutter default when no
release keystore is configured) — fine for sideload testing, **not** for
any store. Add your own keystore before any wider distribution.

Local build:

```bash
flutter build apk --debug    # build/app/outputs/flutter-apk/app-debug.apk
flutter build apk --release  # build/app/outputs/flutter-apk/app-release.apk
```

> **Build status — retried 2026-12-05 ~06:52 UTC after the user switched
> `other_tcp` Deny → Ask: still NO local APK.** `flutter pub get` ✅,
> `flutter analyze` 0 errors ✅. What the retry proved, layer by layer:
> (1) the dead relay proxy (`127.0.0.1:3129` in `~/.gradle/gradle.properties`)
> was removed; (2) Java's trust store was missing entirely
> (`/etc/ssl/certs/java/cacerts` did not exist) — regenerated with
> `update-ca-certificates -f`, and a plain Java HTTPS test to
> `services.gradle.org` now returns HTTP 200; (3) the Gradle wrapper
> looked in `/root/.gradle` (JVM `user.home` = `/root`, not `$HOME`) where
> only a partial `.part` download existed — the complete 8.12
> distribution was seeded there, so the wrapper download no longer
> happens and a Gradle daemon now starts (pid 10466, port 36057).
> (4) **Remaining blocker, proven with a minimal Java test: a Java
> process connecting to another Java process on 127.0.0.1 connects OK
> but receives 0 bytes** (`readAllBytes()` empty) — the Gradle client
> therefore gets "A new daemon was started but could not be connected
> to" / "The first result from the daemon was empty", and the daemon
> shuts itself down. Python loopback TCP works fine, so this is
> specific to JVM socket traffic in this VM. Gradle always needs that
> client↔daemon channel, even with `--no-daemon`, so **no local Gradle
> build can succeed here until the runtime stops intercepting JVM
> loopback traffic** — the `other_tcp` switch alone did not fix it.
> **Use the GitHub Actions build above to get the APK** — Actions
> runners have direct internet and the workflow is already written
> and ready.

## API mapping (app → backend)

| App call | Backend endpoint |
|---|---|
| health check | `GET /api/health` |
| login / register / guest / bind | `POST /api/auth/login`, `/register`, `/guest`, `/bind` |
| wallet, history, daily bonus | `GET /api/wallet`, `GET /api/wallet/history`, `POST /api/wallet/daily-bonus` |
| transfer limits, transfer | `GET /api/transfer/limits`, `POST /api/transfer` |
| referral | `GET /api/referral/me` |
| levels, Teen Patti | `GET /api/game/levels`, `POST /api/game/teenpatti/start`, `POST /api/game/teenpatti/action` |
| Dragon Tiger, Andar Bahar | `POST /api/game/dragon-tiger/bet`, `POST /api/game/andar-bahar/bet` |

Transfer rules are enforced server-side: players max 2/day, max 500/
transfer, new accounts locked 48h; dealers 20/day, max 5000; bonus coins
can never transfer or bet. See `lib/api.dart` (`ApiClient`).

## Tests

```bash
# Backend on a throwaway DB first:
DB_PATH=/tmp/patti-flutter-test.db PORT=3101 node server.js   # in ../patti-dealer-mvp-step1
TEST_SERVER_URL=http://127.0.0.1:3101 flutter test
```

`test/api_test.dart` (4 tests, all passing 2026-12-05): health + login +
wallet arithmetic; levels + Teen Patti start (pot 4, 4 players × 3 cards)
+ show to finished; Dragon Tiger + Andar Bahar bets settle with real
cards/payouts; transfer limits (2/day, max 500) + bonus-only guest bet
refused. `flutter analyze`: 0 errors.

## Known limitations (honest list)

- Teen Patti is **bots only**; bot stakes are house-subsidised (see the
  backend README) — the admin pool slowly drains to human winners over
  many hands. Real multiplayer rooms are the production fix.
- Teen Patti games live in server memory — a server restart loses an
  active hand (balances are safe in the SQLite ledger).
- No sound/music, no real avatars (initials circles), no chat.
- The 15s turn timer on the Teen Patti table is display-only; the
  server never times a hand out.
- Daily Spin from the web UI is not in the app; Daily Bonus is the real
  server-paid bonus.
