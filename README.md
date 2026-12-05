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
| **Multiplayer Teen Patti room**: same table, live room with real players, turn timer, Packed/Seen/Offline badges, winner overlay | ✅ (see below) |
| Dragon VS Tiger board: red Dragon vs blue Tiger, Tie 8:1, chip picker 10/50/100/500, history strip | ✅ |
| Andar Bahar board: middle card, red Andar vs blue Bahar, cards dealt one by one | ✅ |
| Wallet (transferable vs bonus), Transfer (live limits), Referral, Profile, Daily Bonus | ✅ |
| Crash, Aviator, Slots, Fishing Joy, etc. | ⏳ Coming Soon (tiles shown, not playable) |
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
| Multiplayer rooms | `GET /api/game/rooms?level=N`, `POST /api/game/rooms/join`, `POST /api/game/rooms/leave`, `POST /api/game/rooms/action` (+ Socket.io `join_room` / `room_state`, see below) |
| Dragon Tiger, Andar Bahar | `POST /api/game/dragon-tiger/bet`, `POST /api/game/andar-bahar/bet` |

Transfer rules are enforced server-side: players max 2/day, max 500/
transfer, new accounts locked 48h; dealers 20/day, max 5000; bonus coins
can never transfer or bet. See `lib/api.dart` (`ApiClient`).

## Multiplayer Teen Patti — how to play

Lobby → **Teen Patti** → pick a level → choose **👥 Multiplayer**
(or **🤖 Bots** for the old instant bot table, unchanged).

- You join a 6-seat room for that level. The hand starts shortly after
  a 2nd player joins — the server holds a brief (~8 s) gather window so
  more players can sit down first. If nobody comes within 10 s, 2 bots
  (Rahim, Karim) fill seats and the hand starts anyway.
- You always sit bottom-centre; other players fill the seats around the
  oval in seat order. Your own cards are always visible; others' cards
  stay face-down until the hand finishes.
- The turn player gets a gold ring + "Your turn" and a countdown from
  `turnEndsAt` — **the 15 s turn is real here**: the server auto-packs
  you on timeout. (On the bot table the timer is display-only.)
- Action bar (only on your turn, while active and not packed): **Chaal**
  (shows the amount — blind = boot, seen = 2× boot), **Pack**, **Show**
  (showdown of all remaining players). **See Cards** calls the `see`
  action once to mark you seen (your cards were already visible to you);
  after that it becomes a local Hide/Show toggle. You can also See while
  waiting for your turn.
- Badges: **Seen** / **Blind**, **Packed** for folded players, **Offline**
  for disconnected players, **WINNER** at showdown. The winner overlay
  shows winner names, every hand with its hand name, pot / fee / payout,
  and **New Hand** (leave + rejoin the same level) or **Lobby**.
- Leaving the screen (back button / Leave) leaves the room: your seat
  is removed while waiting/finished, and you are folded if the hand is
  active. Finished rooms stay readable for 5 minutes server-side.

### Socket vs polling (`lib/mp_socket.dart`)

Live updates use Socket.io (`socket_io_client`, token in
`handshake.auth.token`; the client emits `join_room` and the server
pushes `room_state` after every change). Actions always go over REST
(`POST /api/game/rooms/action`), which is the source of truth — the
full room comes back in the response.

If the socket cannot connect or drops, the client falls back to REST
polling every 2 s and shows a small "Polling…" hint under the pot.
Polling is degraded by design: the server has no GET-single-room
endpoint, so a *waiting* room is refreshed by re-joining it (safe —
the server returns the full room for a player already seated in a
waiting room), while an *active* room only merges the `listRooms`
summary (pot / status / connected flags) until your next action
returns the full room. The socket reconnects automatically when it
can, and polling stops.

### Tests

```bash
# Backend on a throwaway DB first:
DB_PATH=/tmp/patti-flutter-test.db PORT=3101 node server.js   # in ../patti-dealer-mvp-step1
TEST_SERVER_URL=http://127.0.0.1:3101 flutter test
```

`test/api_test.dart` (5 tests, all passing 2026-12-05): health + login +
wallet arithmetic; levels + Teen Patti start (pot 4, 4 players × 3 cards)
+ show to finished; Dragon Tiger + Andar Bahar bets settle with real
cards/payouts; transfer limits (2/day, max 500) + bonus-only guest bet
refused; **multiplayer: two raw-`http` logins (player1, player2) join
level 1, form one room with 2 humans and 0 bots, wait out the 8 s
gather window, alternate chaals until finished, assert
`result != null` and pot/fee/payout are ints**. `flutter analyze`: 0 errors.

## Known limitations (honest list)

- Teen Patti **vs bots** is house-subsidised (see the backend README)
  — the admin pool slowly drains to human winners over many hands.
  Multiplayer rooms use real stakes from every player, so they are the
  production fix; bot games remain for instant play.
- Teen Patti games live in server memory — a server restart loses an
  active hand (balances are safe in the SQLite ledger).
- No sound/music, no real avatars (initials circles), no chat.
- The 15 s turn timer on the **bot** table is display-only; the server
  never times a bot hand out. In multiplayer the 15 s turn is real
  (server auto-packs on timeout).
- Daily Spin from the web UI is not in the app; Daily Bonus is the real
  server-paid bonus.
