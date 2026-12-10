# Changelog

Reverse chronological. See `instructions.md` §8 for entry requirements.

## 2026-12-11 — Scoring: wrong-move penalties and a longer par time (1.1.1, Android build 41)

Owner request. Version name 1.1.0 to **1.1.1** (`project.godot`); Android version code is **41** (Play already has 1.1.0 build 40 in review; set locally in `export_presets.cfg`, not touched here). Nothing was built or published.

### Changed
- `Economy.PAR_SECONDS_PER_ARROW` 1.5 to **3.0**. The curve is the same (`200 * par / (par + seconds)`, max 200): at par 100, at twice par 67, at half par 133.
- **Wrong moves** = every wasted tap of the attempt (blocked tap or wrong colour). New `GameController.wrong_moves`: undo does not lower it, restart resets it. (`wasted_taps`, which undo does lower, still decides the stars.)
- New level score, `Economy.level_points(stars, seconds, arrows, wrong_moves)`: 0 wrong = 100 x stars + speed bonus; 1 = 100 x stars; 2 = 80% of that; 3 = 50%; 4 or more = 0 points. Whole points. The level still counts as cleared, and stars and coins are unchanged. The maximum per level stays 500.
- Applies to Normal mode and tournaments alike (`TournamentSession.record` uses the same function).
- The win panel shows the breakdown ("Speed bonus +142", "1 wrong move: no speed bonus", "2 wrong moves: -20%", "4 wrong moves: 0 points"). The Profile leaderboard caption explains the penalties.

### Kept
- Existing per-level best scores were saved under the old formula. They are **not migrated**; a best never decreases, so an old best can stay higher than the new rules would give.

### Tests
- New `_test_wrong_move_scoring`: bonus at par, 2x par and 0.5x par; each wrong-move tier; undo not clearing the count; restart resetting it; 4+ wrong still clears; tournament scoring. 1002 passed, 0 failed.

## 2026-12-10 — Android build number corrected to 40

Play Console already has version code 39 (the 1.0.0 in production), so 1.1.0 is built as **code 40**. Only the local export setting (`export_presets.cfg`, gitignored) changes, so no code or version name changes. Entries below that say build 39 are superseded by this one. Nothing was built or published from this repo.

## 2026-12-10 — Tournament mode merged to `main`; version 1.1.0 (build 39, now 40)

Owner request: merge `multiplayer` into `main`, bump the version, no build and no release.

### Changed
- `multiplayer` merged into `main` (tournament mode, winners' hour, live daily/weekly board ids).
- Version name 1.0.0 to **1.1.0** (`project.godot`). Android version code 38 to **39** (`export_presets.cfg`, gitignored, so it is not in the commit; set it again on a new machine, `docs/release.md` §2).
- Period boundaries stay as the server sends them (`07:00Z`): Google's leaderboards reset at midnight UTC-7 all year (owner, 2026-12-10), so the app has no Pacific-time logic.

### Not done
- No 1.1.0 build, no upload, no store release. iOS build number untouched (Tournament mode is hidden on iOS).

## 2026-12-10 — Winners' hour, and the live Play Games boards

Owner request: the server now sends `closes_at` (ends_at minus 1 hour) and `phase` ("open" or "results") per tournament. The Winners' hour section of the owner's brief was not attached; this follows the owner's message.

### Added
- **Contract change (requested by the owner):** `closes_at` (ISO 8601 UTC, after `starts_at`, not after `ends_at`) and `phase` (`open` or `results`) are now required fields; a missing or invalid one counts as no connection.
- From `closes_at` to `ends_at`, by server time only (never the device clock), or whenever the server says `results`: no new rounds, no recorded clears, no submits for that tournament. A round finished then says "Winners' hour has started. This score did not count." The other tournaments keep playing.
- The card in winners' hour shows the top 3 (Play Games `loadTopScores`, DAILY / WEEKLY / ALL_TIME span like the leaderboard screen), the player's own rank (`loadPlayerScore`) and "next round in" a countdown to `ends_at`. Results reload at most once a minute.
- `data/play_games.json`: `tournament_daily` `CgkI49CE1KgPEAIQBA`, `tournament_weekly` `CgkI49CE1KgPEAIQBQ` (all three boards published in Play Console; monthly `CgkI49CE1KgPEAIQBg` comes from the server).

### Checked (Windows, Godot 4.7.2)
- 970 tests pass, 0 failed; 2720 level/transform pairs solvable.
- Not done: the winners' hour on a device (the live server is only "open" outside its last hour), Play Games sign-in and real leaderboard reads, which need a key registered in Play Console.

## 2026-12-10 — Tournament mode (Android), branch `multiplayer`

Owner brief: Daily, Weekly and Monthly tournaments on Google Play Games leaderboards, internet required, same seeded levels for everyone in a period. Not merged to `main`, not released.

### Added
- `seeded_rng.gd` (SplitMix64, first 16 hex chars of the seed as the 64-bit state), `tournament_levels.gd` (seeded shuffle of the 200-level pack, transform per level, turner levels rotations only, seeded colour order, source moves/countdown/flip timing kept), `tournament_schedule.gd` (response parsing, server-time clock, 10-minute refresh rule), `tournament_state.gd` (own save `user://tournament.json`; resets when the period changes), `tournament_service.gd` (HTTP fetch, gate, level cache), `tournament_session.gd` (scoring with the normal `Economy` rules, never touching `Progress`), `tournament_screen.gd` (three cards).
- Play Games: `tournament_daily`/`tournament_weekly` ids in `data/play_games.json` (empty until the owner creates them, `docs/release.md` §6b), leaderboard opened with DAILY / WEEKLY / ALL_TIME spans, totals sent after each clear, queued and retried every 30 s only while the same period runs.
- Home: Normal / Tournament switch, shown only when the Play Games plugin is present (hidden on iOS, desktop, tests).
- `GameController.fixed_color_order`: tournaments play the period's colour order on every attempt; Normal mode still draws randomly.
- `data/tournaments.json` (`api_base`, pack, timeout, refresh), fixtures in `tests/fixtures/`, `tools/check_tournament_levels.gd` (all levels under all allowed transforms).

### Server contract used (unchanged from the brief)
`GET {api_base}/v1/tournaments` returns `server_time` and, per `daily`/`weekly`/`monthly`, `period_id`, `starts_at`, `ends_at` (ISO 8601 UTC, `...Z`), `seed` (64 lowercase hex) and `leaderboard_id` (null for daily/weekly; null monthly = "Coming soon"). A non-200, bad JSON or any missing field counts as no connection.

### Decisions
- Hints, undo and extra moves still cost Normal-mode coins in tournaments; no coins, stars or badges are earned there.
- Ads follow the same `AdPolicy` rules, counting the tournament level index.

### Checked
- Windows, Godot 4.7.2: `tests/run_tests.gd` 949 passed, 0 failed. `tools/check_tournament_levels.gd`: 2720 level/transform pairs (both packs, every allowed transform), 0 failed.
- Not done: any run on a device, real server, Play Console boards.

## 2026-11-23 — Levels 101–200 frozen; Android update prepared

Owner: the Play Store version has 100 levels per mode; the 200-level version was deployed first on Apple and now goes to Play as an update.

### Changed
- `data/levels.lock.json`: all 200 levels per pack frozen (first 100 fingerprints identical to before). The levels are the ones in the uploaded iOS build (commit `2108c53`). The freeze test now expects 200.

### Checked (Windows, Godot 4.7.2)
- 780 tests pass. `tools/build_android.sh` built `arrowlock-1.0.0-b38-arm64-v8a.apk` (internal key, test ads); it passes the 16 KB page check.
- **Not done:** signed release AAB, any run on an Android device, upload to Play.

## 2026-11-23 — iOS release prep: tracking prompt, ad networks, version 1.0.0

Owner's iOS release brief: real AdMob ids (already in), ATT, Google's current SKAdNetwork list, Game Center on, A12 minimum kept, encryption flag, version 1.0.0 build 1, upload to App Store Connect without submitting.

### Added
- **ATT:** `NSUserTrackingUsageDescription` = "This lets us show you more relevant ads. You can still play if you say no." (`ios_export.cfg` `[ATT]`). `Ads` asks for tracking after the consent step and starts the SDK only after the answer (`"ios_ask_tracking": true` in `data/ads.json`); either answer starts ads, a no without the advertising identifier. Android never asks.
- 5 tests: the ask comes before the SDK starts, both answers start it once, Android never asks, `ios_ask_tracking` matches the ATT text in the build.

### Changed
- `addons/AdmobPlugin/model/MediationNetwork.gd` (third-party, local patch): Google's SKAdNetwork list brought to the current 50 ids (developers.google.com/admob/ios/3p-skadnetworks, updated 2026-01-30); `wg4vff78zm` was missing.
- Version name 0.3.0 → **1.0.0** (`project.godot`, shared with Android). iOS build number 1.
- `tools/build_ios.sh --device` also finds a device that is paired but shown as "available" (over the network).
- Unchanged by request: Android AdMob ids, the A12 minimum (`iphone-ipad-minimum-performance-a12`), bundle id `dev.imrn.arrowlock`, `ITSAppUsesNonExemptEncryption` false, Game Center entitlement on.

### Checked
- 780 tests pass. The exported Info.plist has the tracking text, the real iOS AdMob app id, 50 SKAdNetwork ids, the encryption flag and the A12 requirement. Installed on the owner's iPad (test ads).

### Release build and upload (2026-11-23)
- `tools/build_ios.sh --release`: tests pass; archive `build/arrowlock-1.0.0-b1.xcarchive` (Apple Development); `build/arrowlock-1.0.0-b1.ipa`, 36,628,207 bytes, SHA-256 `063e22bcd04fe848d77450a93995bb03764760d333f1810e589ab1921d0dd82c`, signed by the Apple Distribution certificate Xcode created for team CW68Z23WQ4; real ads; commit 2108c53.
- Fixed in the script: the distribution-certificate check piped `codesign` into `grep -q`, which fails under `pipefail` even when the certificate is right.
- Uploaded with `xcodebuild -exportArchive` (destination upload, version and build number not changed by Xcode): **1.0.0 (1) uploaded to App Store Connect**, "Upload succeeded", package processing. Not submitted for review. Warnings only: no dSYMs for GoogleMobileAds and UserMessagingPlatform (Google ships those frameworks without symbols; crash reports inside them are not symbolicated). Processing status could not be read from here (no App Store Connect API key).
- Note: App Store Connect's version record is "1.0" while the build says 1.0.0; if App Store Connect does not offer the build for version 1.0, rename the version record to 1.0.0.

## 2026-11-23 — Levels unlock one at a time

Owner request: players unlock levels by clearing the one before, apart from the first few.

### Changed
- `Progress.is_level_unlocked`: levels 1–3 of each mode are open (`Economy.OPEN_LEVELS`); every other level opens when the level before it is cleared. A world opens with its first level. Replaces the old rule (a whole world opened after 8 of its previous world's 10 levels were cleared; `Economy.WORLD_UNLOCK_CLEARS` removed).
- Level select: each tile is locked or open on its own; a locked world says "Clear level N to unlock". Next on the win panel now always goes on to the following level (it used to return to the menu at a locked world), except after the last level of the pack.
- Existing saves: a cleared level stays open, and so does the level after any cleared level, so players who skipped levels under the old rule keep what they reached; the skipped levels are open to clear.
- Trade-off: one hard level now blocks progress (the old rule allowed skipping two per world). Hint and +3 moves are the way past.

### Checked
- 771 tests pass (unlock rule for both modes and old saves, tile states, Next behaviour). Menu screenshot: levels 1–3 open, the rest locked.

## 2026-11-23 — Real AdMob ads on iOS

Owner created the iOS app and interstitial unit in AdMob (frequency cap one ad per user every 3 minutes, as on Android).

### Changed
- `addons/AdmobPlugin/ios_export.cfg`: `is_real=true`, `[Release] app_id="ca-app-pub-1106747567696734~5954632193"`.
- `data/ads.json`: `ios_interstitial_unit_id` = `ca-app-pub-1106747567696734/7100192908`. Ids are public by design.
- The game's own ad rules are unchanged and the same on both platforms: no ads before level 11, only when leaving a result panel, at most every 3 rounds and 180 s. The AdMob cap is a second limit on Google's side.

### Checked
- 764 tests pass (the real-id checks for iOS now run). An iOS export carries the real app id as `GADApplicationIdentifier` and Google's SKAdNetwork list (49 entries); no tracking text (ATT off). Device builds from `tools/build_ios.sh --device` still use Google's test unit; only `--release` uses the real one.

## 2026-11-23 — iPad testing, iPad screen, Game Center leaderboard on iOS

Owner asked to test on their iPad without the App Store, then for the game to fill the iPad screen, then for a Game Center leaderboard on iOS (Play Games is Android-only).

### Added
- `tools/build_ios.sh --device`: exports, builds, installs and opens the game on the iPhone or iPad connected by cable. Signs with the owner's paid team `CW68Z23WQ4` (development profile valid 365 days; a free Apple ID would give 7). Installed and run on the owner's iPad (9th gen), Xcode 27.2.
- iPad: the iOS preset targets iPhone and iPad (`targeted_device_family=2`), so the game fills the screen (portrait). The layout already adapts (checked in screenshots at 3:4). App Store Connect will ask for iPad screenshots.
- **Game Center** (iOS): `scripts/services/game_center_bridge.gd` gives the GameCenterKit plugin (v1.0.1, MIT, github.com/keremvatandas/godot-ios-gamecenter) the calls and signals of the Play Games plugin, so `PlayGames` and the Profile screen serve both. At launch Apple's sign-in sheet or "Welcome back" banner appears; the score is sent as on Android; the Profile shows the Game Center name (no picture: the plugin has none, the local avatar stays) and wording names only Game Center. Leaderboard ids `arrowlock.score.easy` / `arrowlock.score.difficult` in `data/game_center.json`.
- The plugin's 124 MB of iOS libraries are not in Git: `tools/build_ios.sh` downloads the release zip and checks its SHA-256 (`addons/gamecenter/` is gitignored). The preset's `entitlements/game_center` switches it on or off (off: the folder gets a `.gdignore`); `--release` requires it on. The script adds `GameKit.framework` to the exported Xcode project and checks the plugin, the framework and the entitlement. `tools/build_android.sh` hides the folder too (no Android library).
- 16 tests: the bridge with a fake GameCenterKit (sign-in at start, returning player not asked again, cancelled sign-in sends nothing, score sent and retried, name shown, leaderboard opens, failed panel harmless), the shipped config, Game Center never used off iOS, no Google wording with Game Center.

### Changed
- Minimum iOS 14.3 → 15.0 (the lowest Xcode 27 builds for).
- Safe-area margins apply only on phones and tablets (a desktop with two monitors pushed the whole UI off the window).

### Checked
- Game Center build: exports, links and signs with the owner's paid team (the signed app and its profile carry `com.apple.developer.game-center`). Not run on a device with Game Center yet (the iPad was disconnected), and sign-in cannot work until the app and leaderboards exist in App Store Connect (paid membership; steps in `release-ios.md` §8).

## 2026-11-22 — 16 KB page size check for Android releases

Owner asked whether the Android build supports 16 KB memory pages (required by Google Play for apps targeting Android 15+). Godot 4.7.2 should already build its engine that way, but nothing checked it.

### Added
- `tools/check_16kb.py` (standard library only): for every 64-bit native library in an AAB or APK, checks that each ELF LOAD segment is aligned to at least 16 KB, and in an APK that uncompressed libraries start at a 16 KB offset. Checked against hand-built good and bad bundles; not yet run on a real Arrowlock build.
- `tools/build_android.sh --release` and `--verify` run it on both artifacts and fail the release if either is not compatible (`docs/release.md` §3, check 7).

### Not changed
- R8 (code shrinking) stays off. It only shrinks the Java/Kotlin plugin code, not the game, so it would not make the game faster, and it can strip plugin classes that need keep rules.

## 2026-11-22 — Colour order, flipping arrows and mixed worlds: levels 121–200 (branch `feat/turning-arrows`)

Owner request: two more mechanics, 20 levels each, then 40 levels mixing everything. Owner decisions (2026-11-22): layout 121–140 colour, 141–160 flipping, 161–200 all three; flip every 0.8 s (Easy) and 0.6 s (Difficult); a wrong colour costs a move; recolouring is random but always fair; colour is the only cue (5–10 pastels, no symbols; I raised the colour-blind risk and the owner chose this).

### Added
- **Colour order** (`colors` on a level, 5–10): each attempt draws a new order of that many pastel colours (`Palette.PASTELS`), shown in a strip above the board with NEXT on the colour needed. The order repeats. After every tap (even a wasted one) every arrow gets a random colour from the order, and then one arrow that can leave without making the level unwinnable gets the needed colour. A free arrow of another colour costs a move like a blocked tap (`wrong_color` signal, "Wrong colour. Tap the colour marked NEXT."). Undo puts the colours back. Hint shows that fair arrow.
- **Flipping arrows** (`flip` on an arrow): swap to the opposite direction every 0.8 s (Easy) / 0.6 s (Difficult) (`Difficulty.flip_period_for`). A tap counts while it points at free space, or less than 0.1 s after it flipped away (`GameController.FLIP_GRACE`). Two dots mark the flip axis, and a 0.1 s half turn shows each flip.
- Solvers treat a flipper as free when either of its two directions is clear (`MoveValidator.can_remove_eventually`, `reachable_ids`), because the player can wait. `replay_wins` waits for flips.
- Generator: `with_flippers` (prefers arrows whose other way is blocked, so a well-timed tap is needed), `colors` and `flippers` spec keys, mixed worlds (turners, then flippers, then the trap hill climb, then colours). A new kind of world starts its own difficulty ramp. `tools/generate_levels.gd --keep N` keeps levels 1..N from the files; it now prints each level's build time.
- Metrics: `flippers`, `timed_flips`, `colors`.
- Content, both modes: World 13 "Color Code", 14 "Rainbow Rush" (colour), 15 "Flip Side", 16 "Quick Draw" (flipping), 17 "Kaleidoscope", 18 "Chaos Theory", 19 "Grand Mix", 20 "Final Lock" (mixed). Tips on levels 121–123, 141–143 and 161–163.
- `scripts/ui/color_sequence_view.gd`.

### Changed
- `GameController.start` takes the flip period and colour count. Fingerprints add `,f` for flippers and `|c<n>` for colour levels, only when present, so all earlier fingerprints are unchanged.

### Fixed during the work
- The removal info sent to the view carried the exit direction and colour, and undo reused it, so an undone flipper came back pointing the wrong way. Undo now keeps the original info.

### Known limits
- Traps in the Easy mixed worlds do not rise steadily (averages 1.9, 3.5, 4.1, 3.8 for Worlds 17–20). Difficult rises (2.9, 4.5, 4.8, 5.6) after a longer hill climb. The test only requires each later mixed world to beat World 17. Turner, flipper and colour counts never drop.
- Some pastels (tan and peach) look alike on screen; colour is the only cue, by owner decision.
- Levels 101–200 are not frozen and have not been played by anyone or run on a device. Building time: Easy 121–200 about 40 min; Difficult 121–160 about 15 min and 161–200 about 60 min.

### Tests (macOS, Godot 4.7.2)
- `godot --headless --path . -s tests/run_tests.gd` → 745 passed, 0 failed (was 669). The game starts headless with no new errors.

## 2026-11-22 — Turning arrows: a new rule for levels 101–120 (not committed)

Owner request: the game is too easy. Cause: removing an arrow can only unblock others, so any free arrow is always a safe move. There are no wrong moves, only wrong taps. Owner decisions: add a new rule rather than retune, use it only in new levels after 100, leave levels 1–100 frozen and unchanged.

### Added
- **Turners**: arrows with a ring that turn 90° clockwise every time another arrow leaves the board. Blocked taps turn nothing; Undo turns them back. A free arrow can now be a trap that makes the board unwinnable. `BoardState` (`turn` flag, `rotate_turners`), `GameController` (`turners_rotated` signal).
- `PuzzleSolver.solve_search`: depth-first search over removal orders. Since every removal turns every turner, the remaining set is the whole state; proven dead positions are shared between searches. `replay_wins` checks a found order through `GameController`.
- Hint on turner boards gives the first move of a winning line. When none exists it says "No way out from here. Undo or retry." and charges nothing. `GameController.is_dead_end`. The rule "lost only at 0 moves" is unchanged.
- Level metrics for turner boards: `turners`, `traps` (fatal free moves along the winning line), `trap_steps`, `safe_starts`.
- Generator: turner worlds (spec keys `turners`, `traps`, `candidates`, `climb`). It builds a solvable board, turns arrows into turners with matching start directions, then hill-climbs towards the trap target. `tools/generate_levels.gd` keeps every locked level as it is and writes only the new worlds (`--all` regenerates everything).
- Content: World 11 "Turning Point" and World 12 "Spin Cycle" in both packs (levels 101–120, Difficult 1101–1120). Easy: 4–16 arrows, 1–6 turners, traps rise 0 → 6 and never drop. Difficult: 12–24 arrows, 3–9 turners, traps 3 → 9 with dips inside World 12 (the generator could not hold the floor on the larger boards).
- Board view: three-quarter ring with an arrowhead on turners (a shape cue, not only colour), and a 0.22 s quarter-turn animation.
- Tutorial tips on levels 101–103 of either mode, shown even when tips are off.

### Changed
- Fingerprints add `,t` only for turner arrows, so all 200 frozen fingerprints are unchanged (tested). Boards with turners count as duplicates only under rotation, not mirroring.
- Badge "All 100 levels cleared" is now "100 levels cleared" ("Clear 100 levels of one mode."); the threshold is unchanged.

### Not done
- Levels 101–120 are **not frozen** (`data/levels.lock.json` still holds 100 per pack). Run `tools/freeze_levels.gd` once the owner has played them.
- Not played by a person; not run on a device. The animation and ring were not looked at on screen.

### Tests (macOS, Godot 4.7.2)
- `godot --headless --path . -s tests/run_tests.gd` → 669 passed, 0 failed (was 608).
- `tools/generate_levels.gd`: Easy 20 levels in about 80 s, deterministic (a second run gave identical metrics). `-- --hard`: about 30 min. Both report 0 failures.

## 2026-11-13 — iOS port started: ads, profile screen, icon, build script (commits `f714d05`, `091940e`)

Owner asked for an App Store readiness check, then for everything that can be done in code. The audit found that iOS had not been started (the plan names Android as the initial platform). Version is not bumped; nothing was released. Steps for the owner are in the new `docs/release-ios.md`.

### Decisions (mine, for the owner to confirm)
- **No leaderboard on iOS in this version.** Play Games is Android-only. Game Center would be a new account service, which `instructions.md` §2 reserves for the owner.
- **App Tracking Transparency off.** No tracking prompt; ads are served without the advertising identifier. Turning it on is described in `release-ios.md` §6.
- **iPhone only**, minimum iOS 14.3 (the ads plugin's minimum).

### Added
- `ios/plugins/`: the iOS half of the AdMob plugin already used on Android (godot-admob v7.0, MIT; `AdmobPlugin-iOS-v7.0.zip`, SHA-256 `96aada90e397e54ecd7c60676a44bc06b5ead17998302b4cf179851e1f90b3cc`). Its GDScript files are identical to the ones in `addons/`. It pulls Google Mobile Ads 12.14.0 as a Swift package at export time.
- `addons/AdmobPlugin/ios_export.cfg`: the Info.plist AdMob app id and the ATT switch. Shipped with `is_real=false` (Google's sample app id) because the iOS AdMob app does not exist yet.
- `data/ads.json`: `ios_interstitial_unit_id` (empty). `Ads` reads the unit id of the platform it runs on and never falls back to the Android one; with no iOS unit id, ads stay off on iOS and the SDK is not started.
- `assets/icon/ios_1024.png` from `tools/make_icon.py`: 1024 x 1024, no transparency, the art enlarged 10% over the navy gradient so the source's rounder corners do not show inside the iOS mask.
- `tools/build_ios.sh`: device build (Xcode project, test ads), `--release` (archive, automatic signing, .ipa, then checks on bundle id, version, build, AdMob app id, plist keys, privacy manifest, build stamp and signature), `--verify`, `--bump`. Reads no credentials. Writes `build/.gdignore` so build output is not packed into the game.
- `.gitignore`: `*.ipa`, `*.xcarchive`, `*.p12`, `*.p8`, `*.cer`, `*.mobileprovision`.

### Changed
- Profile screen: where Play Games is not set up (iOS, desktop) the leaderboard card is hidden and no text names Google or Play Games; the editor note says only "Saved on this phone only." It used to say "The online leaderboard works in the Google Play version of the game.", which the App Store rejects. Android builds with Play Games configured look the same as before. When Play Games is set up but one mode has no board, the caption now reads "The online leaderboard is not available for this mode."
- `addons/GodotPlayGameServices/export_plugin.gd` (third-party, local patch): `_export_begin` returns at once for platforms other than Android. Without it every iOS export logged "Cannot call method 'store_string' on a null value".

### Found while testing
- The plugin's native library is only linked when the iOS preset has `plugins/AdmobPlugin=true`; without it the export succeeds and the app never shows an ad. The build script checks the preset and the generated project.
- Godot 4.7.2's iOS libraries reference iOS 26 SDK symbols, so Xcode 16.4 cannot link the app. Xcode 26 is required.

### Tests and builds (macOS 15, Godot 4.7.2, Xcode 16.4)
- New tests: each platform reads its own unit id; iOS without a unit id leaves ads off and the game carries on; `ios_export.cfg` exists, has the ATT keys, and `is_real` is true exactly when the iOS unit id is set; real iOS ids are not copies of Android's; the plugin descriptor is present; the iOS icon is 1024 x 1024 without transparency; without Play Games the leaderboard card is hidden and no reachable text names Google, Play or Android; with it the card and the note are shown.
- `godot --headless --path . -s tests/run_tests.gd`: **608 passed, 0 failed**.
- `tools/build_ios.sh`: exported `build/ios/Arrowlock.xcodeproj`, export log without errors; Info.plist has `GADApplicationIdentifier`, 49 `SKAdNetworkItems`, `ITSAppUsesNonExemptEncryption` false, portrait only; the game data carries the stamp `{"build": 1, …, "test_ads": true}`.
- `xcodebuild -project Arrowlock.xcodeproj -target Arrowlock -configuration Release -sdk iphoneos CODE_SIGNING_ALLOWED=NO build`: all sources and Google's SDK compiled; the link failed only on `_CADynamicRangeAutomatic`, `_CADynamicRangeConstrainedHigh`, `_CADynamicRangeHigh`, `_CADynamicRangeStandard`, `_MTLTensorDomain` (iOS 26 SDK); the storyboard and asset catalog were not compiled because that Xcode has no iOS platform installed.
- `tools/build_ios.sh --release` and `--verify`, with temporary values that were reverted: stopped with the right message at a missing Team ID, missing iOS ad ids, and Xcode older than 26.
- **Not run:** archive, signing, .ipa export, the checks on a signed app, and any run on an iPhone or simulator.

### Machine changes on the owner's Mac (outside the repository)
- Godot 4.7.2 export templates installed in `~/Library/Application Support/Godot/export_templates/4.7.2.stable`.
- Ruby gem `xcodeproj` 1.28.1 installed for the user (`gem install --user-install`).
- `export_presets.cfg` (gitignored) created with an iOS preset; the Team ID is empty.

## 2026-11-12 — Interstitial frequency: 3 eligible rounds and 180 seconds

Owner: no ads until level 10 is crossed; ads only after a win or a loss, never mid-round; an ad at most once every 3 finished rounds or 3 minutes, whichever is higher. Interpreted as both conditions (3 eligible rounds and 180 seconds) because "whichever is higher" is the more restrictive of the two. Version is not bumped; this is not a release.

### Changed
- `AdPolicy` now requires both at least 3 finished eligible rounds (level 11+ in either tier, win or loss; replaying the same level counts) and at least 180 seconds since the last ad. Levels 1–10 never count and never start the timer. The first ad of a fresh install also needs both; the 180-second timer starts on the first eligible finished round, not at install. Counters (rounds since the last ad, and the window-start Unix time) are stored in `user://ad_policy.json` so a restart does not reset them. If a saved window start is in the future (clock skew), it is treated as now and that correction is saved.
- A finished round is recorded when the player leaves the win or lose panel (Next, Retry, Replay, Menu), which is also the only moment an ad may appear. "+3 moves" is still not a finished round and never shows an ad. If an ad is due but none is loaded, the slot is not consumed, so a later leave can still show it.
- `data/ads.json`: `min_seconds_between` is 180, and a new `min_rounds_between` is 3. AdMob unit ids are unchanged.
- The ads service now uses wall-clock Unix time for the policy (was a session-only monotonic clock).
- `docs/release.md` §6a and `docs/currentstate.md` updated to the new rule.

### Tests
- Policy: levels 1–10 never (both tiers), first ad needs 3 rounds and 180 seconds from the first eligible round, ineligible rounds ignored, same-level replays count, AND logic both ways, reset after a shown ad, persistence across a new instance, future timestamps clamped and saved, shipped config is 11 / 180 / 3, unit id unchanged.
- Ads service and game screen: consent and stamp paths unchanged; frequency uses the new AND rule; a missing loaded ad does not consume the slot; placement tests still check no ad over the panel, ad before Menu, Replay waits, +3 moves never, level 1 never.
- `godot --headless --path . -s tests/run_tests.gd` with Godot 4.7.2 stable: **595 passed, 0 failed**.
## 2026-11-08 — Release check fix: AAB asset pack path; build 38 verified

- The owner ran `tools/build_android.sh --release` and both artifacts were exported and signed, but the check stopped with `KeyError: base/assets/data/build_info.json`. Godot 4.7 puts the game files of an AAB in an install-time asset pack (`assetPackInstallTime/assets/`), not `base/assets/` (diagnosed by the owner's review agent; confirmed by listing the bundle). The check now looks in the asset pack, then `base/assets/`, and says clearly if the stamp is missing. The APK check already used the right path (`assets/`).
- New `tools/build_android.sh --verify`: re-runs the configuration and artifact checks on existing release files without rebuilding or a key.
- Build 38 verified with `--verify`, all checks passed:
  - `build/arrowlock-0.3.0-b38.aab`: 33,551,529 bytes, SHA-256 `7df81ba30540c99a075a1526298b193f777add5c0b278517b247ccaceed441c5`; package `dev.imrn.arrowlock`, 0.3.0 (38), arm64-v8a; real ads stamp; signature verified, upload key SHA-1 `57:AC:89:CF:26:6A:D1:8D:16:07:ED:4E:EA:C4:34:9C:41:50:08:75`.
  - `build/arrowlock-0.3.0-b38-arm64-v8a-upload.apk`: 91,436,002 bytes, SHA-256 `69223f6488c0dfde2d4e6612a68afe2ed0f30f123e436354a234800023e785af`; same key; test ads stamp.
  - Built from commit `6440245`. Not uploaded; not run on a device.

## 2026-11-08 — Play release workflow: signed AAB, verification, test ads on APKs

Owner asked for Play Store AAB readiness (audit first, then approved): one release command makes an AAB and an APK, the upload key folder is given at build time, APKs use test ads and only the AAB uses real ads.

### Audit findings (before changes)
- Gradle build, package `dev.imrn.arrowlock`, arm64-v8a, `*.json` filter, launcher icons, Vibrate, Game ID `526309730403` and both leaderboard ids were already correct. Internet / network state come from the plugins; no extra permissions.
- Gaps: export format was APK only; signing used the internal keystore; no AAB build or verification; `release.md` still named version code 32; every build, including sideloaded APKs, served real ads.
- `aapt2` cannot read an AAB's (protobuf) manifest; downloading Google's bundletool was not permitted in this environment, so a small reader was written instead.

### Added
- `tools/build_android.sh --release <key folder or env file> [--bump] [--overwrite]`: runs tests, validates the export and data configuration, exports `build/arrowlock-<v>-b<code>.aab` (real ads) and `build/arrowlock-<v>-b<code>-arm64-v8a-upload.apk` (test ads), both with the upload key, then verifies bundle structure, package, version name and code, arm64-v8a, Play Games `APP_ID` and Game ID, the real AdMob app id, the build stamp, `jarsigner -verify`, the AAB and APK certificate SHA-1 against `57:AC:89:CF:26:6A:D1:8D:16:07:ED:4E:EA:C4:34:9C:41:50:08:75`, and prints size and SHA-256. Refuses to replace existing artifacts without `--overwrite`. Credentials come from `<folder>/upload.env` or a hidden prompt; export logs have the password masked; nothing is stored in Git or CI. The preset's export format is switched to AAB (`1`) only for that export and restored on exit, even after a failure.
- `tools/aab_manifest.py`: dependency-free reader for the AAB's protobuf manifest (package, versions, permissions, meta-data, ABIs).
- `scripts/services/build_info.gd`: reads the build stamp. The plain APK workflow is unchanged except that it now stamps `test_ads: true`.
- `Ads` obeys the stamp: a test-ads build always uses Google's test interstitial unit, whatever `data/ads.json` says.
- Godot 4.7.2 export format values checked by exporting a probe: `gradle_build/export_format=1` produced a real bundle (`BundleConfig.pb`, `base/manifest/`, `base/lib/arm64-v8a/`).
- Tests: test-ads stamp forces test ads, release stamp keeps real ads, no stamp defers to `ads.json`, a broken stamp forces nothing. 570 passed, 0 failed.

### Docs
- `release.md`: version code 38 as the candidate (subject to Play Console), both workflows, signing without passwords, the verification list, and the upload-key vs Play App Signing SHA-1 distinction (two Android OAuth credentials). AdMob notes updated for the stamp.

### Not done (owner)
- Signed release build not run yet: it needs the upload key credentials at build time.
- Play Console: upload, Play App Signing enrolment and its SHA-1, both OAuth credentials, Data safety, ads and Advertising ID declarations. No upload or publish was attempted.

## 2026-11-08 — Play Games ids, score cap from level count, build number in About (build 38)

### Changed
- `data/play_games.json`: `score_easy` = `CgkI49CE1KgPEAIQAA`, `score_difficult` = `CgkI49CE1KgPEAIQAQ`. The online leaderboard is now switched on in builds.
- Play Games Game ID `526309730403` set in the export preset (`godot_play_game_services/game_id`; the plugin writes it to the `game_services_project_id` string resource). The preset is gitignored; `docs/release.md` §2 records the value.
- Leaderboards in Play Console now accept 0 to 1,000,000 (owner). `Economy.LEADERBOARD_MAX = 1_000_000`. The saved "already sent" score is bounded by that on load, then capped at `MAX_LEVEL_POINTS × the mode's real level count` once the packs are loaded (`Progress.cap_leaderboard_sent`, called from `main.gd`). It used to be a fixed `MAX_LEVEL_POINTS × 100`, which would have wrongly capped scores after a 400-level expansion.
- About in Settings: the version already came from `project.godot` (0.3.0 since build 32; "0.2.0" was an older install). It now also shows the build number, e.g. "Arrowlock 0.3.0 (build 38)", stamped by `tools/build_android.sh` into the gitignored `data/build_info.json` on every build.
- Tests: score cap (board limit, 100- and 400-level modes, empty pack), version text with and without a build stamp. 566 passed, 0 failed.

### Not done
- Release AAB and upload-key SHA-1: dropped by the owner for now.

## 2026-11-08 — Profile screen with Play Games name and picture (build 37)

Owner: players should see a profile with their badges, leaderboard name and picture; take what Google allows from the Play account, otherwise let players enter their own details.

### Added
- **Profile screen** replaces the Trophies screen (`profile_screen.gd`, renamed from `trophies_screen.gd`); the menu's star button is now a person button.
- **Signed in to Play Games:** the card shows the Play Games gamer name and profile picture (`PlayGames.player_name`, `player_picture`). The name is the one other players see on the leaderboard; the leaderboard card says "You appear as <name>". Loaded with the plugin's `loadCurrentPlayer`; the plugin downloads the picture through Google's ImageManager into the app's private files and reports it with `imageStored`. This is Play Games' public gamer profile, not the Google account: no email, no real name, no extra permission. Read-only in the game (Google does not let apps change it).
- **Not signed in:** a local nickname (max 16 characters, cleaned of control characters) and one of 8 built-in avatars (`avatar_view.gd`), saved on the phone only and never sent anywhere. No photo upload: it would need storage access and raises privacy and moderation issues for a public leaderboard. A "Sign in with Play Games" button shows when Play Games is configured in the build.
- Save gains `profile_name` and `profile_avatar` (save stays v2; older saves get "Player" and the first avatar).
- New `person` glyph.
- Tests: name cleaning, damaged fields, save round-trip, editor flow, sign-in from the profile, gamer name and caption, picture shown only after the right `imageStored`, broken player record ignored, menu button. 559 passed, 0 failed.

### Known
- Play Games part not run on a device and inert until the Play Console setup is done (Game ID and leaderboard ids, `docs/release.md` §1).
- Play Games v2 has no in-game sign-out; players manage it in the Play Games app.

## 2026-11-08 — New app icon (build 36)

Owner supplied the icon art (navy rounded square, green and white chevrons) for the phone's app list.

### Added
- `tools/icon_source.png` (owner art, 1254x1254) and `tools/make_icon.py` (Pillow), which writes `assets/icon/`: `icon_512.png` (rounded square, transparent corners; project icon and legacy launcher icon), and Android adaptive icon layers `adaptive_foreground_432.png` (chevrons only, cut out by brightness, sized to stay inside the 66 dp safe circle), `adaptive_background_432.png` (navy gradient) and `adaptive_monochrome_432.png` (Android 13 themed icons). Adaptive layers are needed because launchers crop icons to circles or squircles; the plain square art would show black corners or be cut.
- `project.godot` `config/icon` → `res://assets/icon/icon_512.png` (was the Godot placeholder `icon.svg`).
- Export preset (gitignored, set locally and documented in `docs/release.md` §2): all four launcher icon slots point at the files above.

### Checked
- b36 APK: `mipmap/icon` is an adaptive icon with background, foreground and monochrome layers; the extracted images are the new art. Previewed under circle, rounded-square, squircle and themed masks. Tests: 542 passed, 0 failed. Not seen on a phone's launcher yet.

## 2026-11-08 — Switching difficulty keeps progress (build 35)

Owner: do not reset progress when a player swaps difficulty. This replaces the 2026-11-05 decision (`level-plan-100.md` §11) that a switch wipes progress.

### Changed
- `Progress.switch_difficulty` only changes the mode in play. Easy and Difficult levels were already stored side by side (Difficult ids are offset by 1000), so nothing else had to change and no save migration is needed.
- Coins and badges are shared between modes (as they already were within a save). Difficult still pays 2x coins, and those coins can now be spent in Easy.
- Settings: tapping the other mode switches at once; the "Reset your progress?" dialog is gone. Caption now reads "Switch any time. Each mode keeps its own progress; coins and badges are shared."
- Leaderboards were already per mode, so nothing changes there.
- Players who switched on an earlier build already lost that progress; it cannot be restored.
- Tests rewritten for the new rule: levels, stars, coins, badges and settings survive a switch and a reload, both modes keep their own clears, Difficult stays playable after switching back. 542 passed, 0 failed.

## 2026-11-08 — Real AdMob ids (build 34)

- Owner created the AdMob app and the interstitial unit. `android_export.cfg`: `is_real=true`, app id `ca-app-pub-1106747567696734~9418380851`. `data/ads.json`: `use_real_ads=true`, unit `ca-app-pub-1106747567696734/1268428091`. Ids are public by design (they ship in every APK).
- b34 manifest checked: carries the real app id. Tests: 545 passed, 0 failed (the real-ids check now runs). Not run on a device.
- Builds from now on serve real ads, including on the owner's phones: register them as AdMob test devices so own impressions/taps are not counted as invalid traffic.

## 2026-11-08 — Interstitial ads after level 10 (build 33)

Owner: show ads after level 10, after every game. Owner choices: levels 11+ in both tiers, at most one ad per 60 seconds, wins and losses both. This approves the ads SDK that `instructions.md` §2 and §4 require approval for.

### Added
- **AdMob interstitials.** Shown when the player leaves an end-of-game panel (Next, Retry, Replay, Menu), not when the panel opens: AdMob forbids interstitials that appear over content the player is looking at, and the result and stars stay visible. "+3 moves" continues the same game, so it never shows an ad. If no ad is loaded, the game carries on at once (it never waits on the network).
- `scripts/core/ad_policy.gd` (which games earn an ad), `scripts/services/ads.gd` (consent → init → preload → show → preload the next; failed loads retry after 30 s, doubling to 5 min). Settings in `data/ads.json`.
- **Consent (UMP)** runs at launch before the SDK starts: the form appears for players who need it (EEA/UK). Without an answer (for example offline on first launch), no ads are requested that session.
- Dependency: `addons/AdmobPlugin` v7.0 + `addons/GMPShared` (MIT, github.com/godot-sdk-integrations/godot-admob, released 2026-05-27; pulls `play-services-ads:24.9.0` through Gradle). Chosen because it is maintained, MIT, supports Godot 4.4+ and includes UMP consent. Alternatives (Poing Studios, mircea35) are older or unmaintained.
- Tests: policy rules, shipped config, the two real/test switches agree, the consent paths, show/close/failed-to-show, backoff, and the game screen (no ad over the panel, ad before the menu, Replay waits, +3 moves never, level 1 never). 544 passed, 0 failed.

### Changed
- APK is about 10 MB bigger (80.6 → 90.8 MB, arm64). The manifest gains `AD_ID` and the ad-services permissions from the SDK.
- `docs/release.md`: new §6a (AdMob setup); privacy policy, Data safety and ads declarations now say the app has ads.

### Known
- Builds show **Google's test ads** until the owner creates the AdMob app and unit and sets the ids (`docs/release.md` §6a).
- Not run on a device: consent form, ad display and the return to the game are verified only with a fake plugin.
- Music may keep playing behind the ad, depending on how Godot pauses on Android; check on a phone.

## 2026-11-07 — 0.3.0 (build 32): speed score for the leaderboard, logo splash screen

Owner: the game is fairly easy, so a star leaderboard (max 300) would fill up with ties; give more points for faster solves.

### Changed
- **Leaderboard posts a score instead of the star total.** A clear scores `100 × stars + speed bonus`. Speed bonus = `round(200 × par / (par + seconds))`, par = 1.5 s per arrow: 200 for an instant solve, 100 at par, 67 at twice par, never zero. Each level keeps its best score (stars and fastest time are tracked separately, so they can come from different runs); the leaderboard gets the sum per mode, at most 50,000. Constants in `Economy` (`POINTS_PER_STAR`, `SPEED_BONUS_MAX`, `PAR_SECONDS_PER_ARROW`).
- Time is counted from the moment the level opens (not the first tap, so studying the board counts), pauses while the win or game-over panel is shown, keeps running after buying +3 moves, and resets on Retry. Time while the app is in the background is not counted.
- Coins are unchanged; speed pays no coins.
- `data/play_games.json` keys renamed `stars_easy`/`stars_difficult` → `score_easy`/`score_difficult` (no ids had been set yet). Play Console leaderboards should be named "Score (Easy/Difficult)" with limits 0 to 50000 (`docs/release.md` §1).
- Save format stays v2: levels gain `best_points` and `best_seconds`. Older saves get 100 per star and no time until a level is replayed.
- Version 0.2.0 → **0.3.0**, build number (version code) 2 → **32**: internal builds had already used 31, and Android will not install a lower code over a higher one. New `tools/build_android.sh` (`--bump` raises the build number, runs the tests, names the APK `arrowlock-<version>-b<code>-arm64-v8a.apk`).
- Boot splash is now the owner's logo (`assets/splash.png`, rounded corners, dark background) instead of the Godot logo.

### Added
- Win panel shows the time, the points of the run and the best score; Trophies shows Score.
- Tests: speed bonus shape, best-score keeping, sums per mode, old-save fallback and clamping, controller timing, time formatting (503 passed, 0 failed).

### Known
- Not tested with players: par time and the bonus size are guesses.
- Scores are computed on the phone, so a modified app could post anything; acceptable for a free game without prizes.

## 2026-11-05 — Owner decisions applied: rising difficulty, frozen packs, trophies, vibration, Play Games leaderboard, release guide

Owner answers to the open questions (recorded in `level-plan-100.md` §11) were applied without waiting for a playtest, as asked.

### Changed
- **Undo** now takes back exactly one tap, wasted or not, and refunds that move; an undone wasted tap no longer counts as wasted (so it no longer costs a star). Still 20 coins. (Before: only removals could be undone.)
- **Clock only in Difficult** (10 s per tap). Easy has no clock at all; it used to start a 20 s clock at level 31.
- **Both packs regenerated to get harder level by level** (owner: "make them incrementally difficult", no review for now). Spec changes in `tools/world_specs*.json`:
  - no breather levels (`breathers: false`); arrow ranges of neighbouring worlds no longer overlap;
  - each world has an explicit, reachable chain-depth range (`depth: [first, last]`) and the generator never picks a shallower board than the previous level (`rising_depth: true`); 250 attempts per level;
  - no reused layouts (`allow_variants: false`). Reuse question (left to the agent): none. Every level is unique, and the old limits stay in the validator only as a safety net.
  - Easy now runs 3 arrows on 3x3 (depth 1, 3 spare moves) up to 40 arrows on 8x11 (depth 16, 4 spare); spare moves fall from 100% to 10% of the arrows. Difficult runs 16 arrows on 5x7 (depth 7) up to 58 arrows on 9x12 (depth 18), always one spare move.
- **Coins retuned** (owner left it to the agent): clear reward 10 → 20, world bonus 25 → 50, 5 per star unchanged. Reason: at the old values a one-star player who bought a Hint (30) on each level was broke within 8 levels. Now that player stays at about break-even.
- Version name 0.1.0 → 0.2.0 for the release candidate.

### Added
- **Level freeze:** `scripts/core/level_fingerprint.gd`, `tools/freeze_levels.gd` and `data/levels.lock.json` (one fingerprint per level of both packs). A test fails if a locked level's layout, size or move limit changes, because saved stars belong to that layout. New levels may only be added after level 100.
- **Trophies screen** (`scripts/ui/trophies_screen.gd`, star button on the menu): stats for the current mode (levels, stars, perfect levels, finished worlds, coins, badges), all 7 badges with how to earn them, and the leaderboard button. Badge names moved to `Progress.BADGE_INFO`.
- **Vibration** (`scripts/services/haptics.gd`): 35 ms on a blocked tap, 60 ms on a win, 160 ms on a loss; a Vibration toggle in Settings (saved as `haptics_enabled`, default on). Uses `Input.vibrate_handheld` on phones only; needs the Vibrate permission in the export preset.
- **Google Play Games leaderboard** (owner approved, "build it now"):
  - Dependency: `addons/GodotPlayGameServices` v3.4.0 (commit e38b618, MIT, about 376 KB including the debug and release AARs) from github.com/godot-sdk-integrations/godot-play-game-services. Picked because it is the maintained Godot 4 plugin hosted by the Godot Foundation. Enabled as an editor plugin; its autoload is not registered, because our code uses the Android singleton directly. Adds the Internet permission to the Android build.
  - `scripts/services/play_games.gd`: optional sign-in (silent check on launch), two leaderboards (star total per mode), submits on sign-in and on each return to the menu. `scripts/core/leaderboard_sync.gd` decides what still needs sending from the saved stars (saved as `leaderboard_sent`); failed submits are retried. Without the plugin or without ids everything is a no-op, so the game works offline and signed out.
  - `data/play_games.json` holds the two leaderboard ids, empty until the Play Console project exists.
- **`docs/release.md`:** Play Console and Play Games setup, export preset, build checks, a device and upgrade checklist, internal test track steps and the Play listing / Data safety checklist (R7).
- Tests: rising difficulty for both packs (arrows, depth, spare moves; level 100 is the peak), no reuse, frozen levels, biggest board at least 40 px per cell at 540x960 (Difficult level 100 measures 50 px), badge texts and stats, vibration and its setting, leaderboard sync, the Play Games service against a fake plugin (sign-in, submit, failure and retry, saved state, opening the board), the Trophies screen, economy balance, and save fields from 0.1.0 saves.

### Docs
- `level-plan-100.md`: status updated (no longer a proposal); §11 now records the owner's decisions.
- `instructions.md`: owner rules: no `Co-Authored-By` lines, work on `main` only, commit as the owner.
- `currentstate.md` rewritten to match the code (the old "nothing from these plans is implemented" line was stale).

### Verification
- Linux container, official Godot 4.7.2 build: `godot --headless --path . -s tests/run_tests.gd` → 472 passed, 0 failed. Generators: 100 levels each, 0 variants, 0 failures. `--quit-after 120` main-scene start: no script errors.
- Not verified: no Android export, emulator or device run today (no Android SDK in that container); the plugin has not been built with Godot 4.7.2 or run on a device; vibration not felt; leaderboard not connected to a real Play Games project; no human has played the new packs.

## 2026-11-02 — Difficulty is chosen in Settings; switching resets progress

### Changed
- The Easy / Difficult buttons moved from the menu to Settings. A player plays one mode at a time and the other is locked. The menu only names the mode in play ("Easy mode" / "Difficult mode") with its rules.
- Choosing the other mode in Settings opens a warning ("Reset your progress?") saying that all stars, coins and badges are erased, that the other mode is locked until switching back, that switching back erases the new progress too, and that it cannot be undone. "Keep my progress" changes nothing; "Erase progress and switch" resets (`Progress.switch_difficulty`): levels and badges cleared, coins back to 100, sound/volume/tips settings kept; saved immediately.
- This replaces the earlier behaviour (both modes open at once, separate progress per mode). Level ids and the Difficult pack are unchanged.

### Verification
- `godot_console --headless --path . -s tests/run_tests.gd`: 408 passed, 0 failed (warning shown first and nothing changes while it is open; cancel keeps progress; confirm erases levels, badges and coins, keeps audio settings, saves, and tells the app; switching back also resets; switching to the current mode is refused).
- Emulator, seeded save (640 coins, 2 levels, 1 badge): tapping Difficult showed the warning with the save unchanged; "Keep my progress" left it unchanged; "Erase progress and switch" wrote `difficulty 1`, 100 coins, no levels, no badges, and the menu then read "Difficult mode" with 0 / 300 stars.
- Not verified: wording by a real player; a restart of the app after switching (the save file was checked, not a cold start).

## 2026-11-01 — Easy and Difficult tiers with a per-tap countdown

### Added
- Two difficulty tiers, switched with an Easy / Difficult button on the menu (Easy is the default; the choice is saved as `difficulty`). Each tier has its own 100 levels, stars, world unlocks (8 of 10 in the previous world, per tier) and progress; Difficult levels are saved under ids 1001 to 1100 (`Difficulty`).
- Countdown (`GameController`): the clock starts at the first tap on an arrow and every later tap on an arrow (blocked or not) refills it; Undo and Hint refill it too; taps on empty cells do not. Running out of time loses the level ("Time's up"; +3 moves is not offered because it would not return the time). Difficult: 10 s on every level. Easy: no clock for levels 1 to 30, 20 s from level 31. The game screen shows the clock as a bar and seconds (capped at 0.25 s per frame so a stalled frame cannot lose a level).
- Difficult pack `data/packs_hard/` (100 levels, draft, NOT owner-reviewed), generated by `tools/generate_levels.gd -- --hard` from `tools/world_specs_hard.json`: 16 to 58 arrows on boards up to 9x12, one spare move, a 93% chance that each arrow is placed on the previous arrow's ray (new `chain` option in `LevelGenerator.generate_board`), and a pull toward few free arrows (`free_weight`). New spec fields `depth_ratio`, `min_slack`, `chain`, `free_weight` (Easy specs unchanged; the Easy pack regenerates byte-identical).
- Difficult pays twice the coins (clear, stars, world bonus). New badge "Difficult cleared" (`hard_clear`). "All 100 levels cleared" now needs 100 in one tier.

### Fixed
- The new tests caught that +3 moves would have charged 50 coins after a timeout without granting the moves; it is now refused before spending.

### Verification
- `godot_console --headless --path . -s tests/run_tests.gd`: 396 passed, 0 failed (new tests: ids, clock rules, tier progress and rewards, hard pack validity, chained generation, menu switch, countdown on the real screen).
- Emulator (dev.imrn.arrowlock): the menu switch highlights Difficult in red and shows its rule; Difficult level 1 shows 17 moves for 16 arrows and "10 s per tap, starts on your first tap"; after one tap the clock read 6.9 s three seconds later; after 10 s idle the "Time's up" panel showed with Retry and Menu only.
- Generator metrics (not a measure of how hard a human finds it): Easy world 10 averages 28 arrows, dependency depth 9, 13 free arrows at the start; Difficult world 10 averages 55 arrows, depth 18, 18 free arrows.
- Not verified: how hard Difficult feels to a person (no playtest); whether 10 s and 20 s are right; clock behaviour after pausing the app; the Easy tier from level 31 on a device.

## 2026-11-01 — Tutorial tips and volume sliders

### Added
- `Tutorial` (pure rules) for the first three levels. Level 1: a tip card and a green pulsing outline on a free arrow that blocks nothing; after the first tap, the blocked arrow is outlined in red and the arrow blocking it in white, with text explaining that tapping a blocked arrow wastes a move; then an encouraging line. Level 2: explains that every tap costs a move. Level 3: mentions Hint and its cost. Tips end once level 3 is cleared for the first time and can be switched back on in Settings ("Tutorial tips"). Saved as `tips_enabled`.
- `GameScreen` tip card and `BoardView` pointers; frames pulse brighter.
- Volume sliders in Settings for music and effects (`VolumeBar`; saved as `music_volume` and `sfx_volume`, 0..1; 1 = the mixed level; values are clamped on load). Effects slider plays a sample on release. Mute toggles still work independently.

### Verification
- `godot_console --headless --path . -s tests/run_tests.gd`: 313 passed, 0 failed. New tests cover each tutorial step against the real level 1 to 3 boards, the tip card and pointers through a full level-1 playthrough on the real screen, tips ending after level 3, the Settings toggle, volume save/clamp/load, correct dB on both buses, drag/press/release behaviour of the slider and its Settings wiring.
- Emulator (dev.imrn.arrowlock), fresh install: level 1 shows the tip and green pointer; after one tap shows the red blocked arrow, the white blocker and the explanation; Settings shows the new toggle and sliders; a real swipe on the music slider wrote `music_volume` 0.4265 to the save file.
- Not verified: how it sounds at different slider positions (no listening here); the tutorial on levels 2 and 3 on the device (covered by tests only); that new players understand the tips (no user test yet).

### Sound feedback
- Audio has not been changed beyond the earlier softening of the clear effect: there is no listening feedback yet. The sliders let the owner set a taste level; specific changes (tone, tempo, which effects feel wrong) need the owner's notes, then edit `tools/make_audio.py` and rerun it.

## 2026-11-01 — Package ID is now dev.imrn.arrowlock

- Owner decision: all apps use the domain imrn.dev, so Arrowlock's Android package ID is `dev.imrn.arrowlock` (was the placeholder `com.ranababu.arrowlock`).
- Changed `package/unique_name` in the local, gitignored `export_presets.cfg`. Rebuilt the debug APK, uninstalled the old package from the Pixel_10a emulator and installed the new one: `adb shell pm list packages` shows `package:dev.imrn.arrowlock`; the app launches to the level select with a fresh save (0/300 stars, 100 coins). Old emulator save data was not migrated.
- Because `export_presets.cfg` is not committed, the ID is recorded here and in `currentstate.md`; the preset must be recreated with it on a new machine.

## 2026-11-01 — Audio, settings and visual redesign

Pushed in small steps (10 commits, `8941d5c` to `467cd94`).

### Audio
- `tools/make_audio.py` synthesises everything from scratch (numpy/scipy, ffmpeg for Ogg): 10 sound effects (`tap_clear`, `tap_blocked`, `hint`, `coin`, `star1-3`, `win`, `lose`, `click`) and a 49 s calm A-minor ambient loop (`assets/audio/`). Original audio, so no third-party licence. Deterministic; rerun to regenerate.
- `AudioManager`: Music and SFX buses, a pool of effect players, looping music, mute per bus, pauses music when the app loses focus. A click sound plays on every button. Win plays a fanfare, then one rising ding per star, then a coin ding if coins were paid.
- Settings screen (gear on the level select): Music and Sound effects toggles, saved immediately (`music_enabled`, `sound_enabled` in the save). About text with version and credits.

### Visual redesign
- Poppins font (SIL OFL, licence in `assets/fonts/`), a palette, a theme with glass, primary and icon button variations, cards, and text styles.
- Vector icons drawn in code (no icon files), animated backdrop (gradient, glow textures, faint drifting arrows on menus only), toggle switch, icon button, progress pill.
- Level select: logo, star and coin chips, Continue button (opens at the first uncleared level), a card per world with its own accent colour, name, progress and tiles (cleared / current with pulse / open / locked with a lock icon).
- Game screen: back button, level and world caption, coin chip, big moves counter with a bar that turns gold then red, board inside a card, helper buttons with icon and coin price, win and game-over panels with animated star pop-in, confetti, and fades between screens.
- Arrows: one flat rounded silhouette per arrow, coloured by direction (cyan up, mint right, coral down, lavender left), with a soft shadow; sparks when an arrow leaves; shake plus red when blocked; gold outline for hints.

### Verification
- `godot_console --headless --path . -s tests/run_tests.gd`: 266 passed, 0 failed. New tests cover the audio manager (buses, mute, unknown sound), sounds fired by game events, settings toggles and saving, design components, level-select states, and the arrow outline.
- Audio files checked objectively (not by ear): no clipping, no start/end clicks, music loop seam jump 0.0076, the "clear" effect spectrum softened after the first check showed it was hissy.
- Emulator: level select, settings (toggle off saved `"music_enabled": false`), game screen on a 3x3 and an 8x9 board, win panel with stars and confetti, menu opening at the right level. Android reports active audio players for the app.
- **Not verified:** how the audio sounds (no listening possible here), confetti and the star pop-in animation as motion (screenshots only), the blocked shake, haptics (not implemented), behaviour on a phone with a notch.
- adb on the emulator is unreliable; one run used a stale app process and showed the wrong Continue level, which a clean rerun disproved.

## 2026-11-01 — R4: interface (level select, game screen, panels, helpers)

### Added
- `LevelSelect`: all 10 worlds with per-level stars (drawn shapes, `StarRow`), locked worlds greyed with the unlock rule, total stars and coins, opens scrolled to the player's current level. Buttons swallow touches, so drag-to-scroll is handled explicitly and a drag's closing tap is ignored.
- `GameScreen`: Menu button, coins, moves left and arrows left, board, Undo / Hint / Restart with prices, win panel (stars, moves and wasted taps, coins earned, world bonus, new badges, Next / Replay / Menu) and game-over panel (Retry, +3 moves for 50 coins once per attempt, Menu). A full-screen dimmer blocks board taps behind a panel.
- `BoardView`: hint highlight (green plus a pulsing outline, so not colour-only) and a shake on blocked arrows in addition to the red flash.
- `main.gd` is now a router: loads `data/packs/` (the draft 100 levels), applies safe-area margins, and maps Android back to "menu from a level, quit from the menu". `AppTheme` gives buttons and panels visible edges. `icon.svg` set as the project icon (the export no longer warns about a missing icon).
- `data/levels.json` (the original 4 levels) is no longer loaded by the game; it is still used by tests.

### Verification
- `godot_console --headless --path . -s tests/run_tests.gd`: 205 passed, 0 failed. New UI smoke tests build the real screens headless: level select counts and locking, drag scrolling and tap suppression, focus scrolling; game screen win, game over, extra moves once, hint and undo coin rules, Next at a locked world and at the end of the pack, blocked-tap flash state.
- Emulator (Pixel_10a, 1080x2424), debug APK:
  - Level select renders all 10 worlds, locked worlds greyed; a save injected with levels 1-90 cleared showed 270/300 stars, 500 coins, worlds unlocked, and the menu opened at World 10.
  - Level 1: Hint spent 30 coins and highlighted the clear arrow; 1 wasted tap then a clean finish gave 2 stars, +20 coins, "First clear" badge, 90 coins total.
  - Six blocked taps gave the game-over panel ("3 arrows left, 6 wasted taps") with all three buttons readable.
  - Level 100 (8x10, 34 arrows, 40 moves) renders with about 126 px cells.
  - Swipes did not scroll the list before the drag fix and do after it.
- Not verified on device: the red flash and shake on a blocked tap (the screenshot after `adb input tap` arrives after the 0.35 s effect ends; the earlier R1 build did capture the red flash; the state is covered by a test), safe-area margins on a device with a cutout (the emulator has none), Android back button, Hint/Undo rejection messages, extra-moves flow on device, startup time (about 10 s on this emulator; not profiled).
- adb on the emulator went offline repeatedly; several runs were discarded. One screenshot came from an unrelated old file on the emulator and was not used.

### Known gaps
- No tutorial or first-run explanation yet; level 1 teaches nothing about blocked taps. No sound or haptics. Settings screen does not exist (`sound_enabled` is saved but unused). No badge screen (badges appear only on the win panel).
- The pack is a draft: no owner review. Level 100 looks easy for a final level (17 of 34 arrows are free at the start).

## 2026-11-01 — R3: level generator, validator, reuse tooling, draft 100-level pack

### Added
- `LevelGenerator` (seeded, offline): builds boards backwards from a removal order; each new arrow's ray must be clear of arrows already placed, so boards are solvable by construction and removing arrow IDs in ascending order is a valid solution. Candidates are scored on dependency depth versus a per-world target; layouts already used are skipped. `make_variant` makes a rotated or mirrored copy under a new name (`variant_of`).
- `BoardCanon` (8 rotations/mirrors, canonical layout key for reuse detection), `LevelMetrics` (arrows, free/blocked at start, dependency depth, bait count).
- `LevelValidator`: per-level (limit >= arrows, greedy + topological + exhaustive solvers) and per-pack (unique ids and names, undeclared duplicate layouts, variant policy: max 15, none in the first 10 levels, at least 10 levels from the source, must truly be a rotation or mirror).
- `PuzzleSolver.topo_solvable` (Kahn's algorithm over the full dependency graph), `MoveValidator.ray_arrows`, `PuzzleRepository.load_dir` and `variant_of` parsing.
- `tools/world_specs.json` (10-world curve from `level-plan-100.md`, master seed 20261101) and `tools/generate_levels.gd` (writes `data/packs/world_01..10.json`, then validates).
- **Draft** pack: 100 levels in `data/packs/`, 100 unique layouts, 0 variants needed. Not owner-reviewed and not yet used by the game; the game still loads `data/levels.json` (4 levels).

### Verification
- `godot_console --headless --path . -s tools/generate_levels.gd`: "Generated 100 levels (0 variants), failures: 0", validator clean (about 16 s).
- `godot_console --headless --path . -s tests/run_tests.gd`: 176 passed, 0 failed (about 5 s). Covers: 1000 generated boards all solvable and solved by ascending IDs; greedy, topological and exhaustive solvers agree on 300 random boards (including unsolvable ones); canonical form stable under all 8 transforms; metrics on known boards; each validator rule; generation determinism; the draft pack files.
- Curve check (printed from the generated metrics): level 1 is 3x3 with 3 arrows and limit 6; level 100 is 8x10 with 34 arrows, depth 9, 17 free at start, limit 40. Arrow count, depth and bait rise by world; the 5th level of each world is a breather.

### Notes and limits
- The chain-depth target (`0.3 x arrows + 0.5 x world`) and bias values are guesses; whether levels feel good is unknown until played. World 1 levels are very small (level 1 has one blocked arrow); the plan's "blocked tap taught on level 3" is not guaranteed by generation and needs a look in review.
- Only the dependency chain is optimised; "visual difficulty" (bait, near-misses) is measured but not targeted.
- No code path uses `data/packs/` yet (R4/R5).

## 2026-11-01 — R2: save v2, stars, coins, helpers (logic)

### Added
- `Economy` (tuning constants: start coins 100, clear 10 + 5/star, world bonus 25, prices Undo 20 / Hint 30 / Extra moves 50 for +3 moves, 8-of-10 world unlock) and `stars_for`.
- `Progress` (pure rules, no IO): per-level stars / best moves / best wasted taps, coins with `spend` (cannot overspend), world unlock, first-clear and improvement payouts, world-complete bonus (paid once), badges (first_clear, clears_10/50/100, perfect_clear, world_perfect), sanitising `from_dict` (clamps negatives, drops invalid levels and unknown badges), `from_v1` migration.
- `GameController.hint()` (a clear arrow, no move cost) and `grant_extra_moves()` (only after a loss, once per attempt; restart resets).
- `SaveService` now persists `Progress` as save schema v2; v1 saves migrate (completed levels become 1 star, unknown wasted taps); corrupt or unknown-version saves fall back to defaults.
- `main.gd`: shows coins; a win records stars and coins; Undo now costs 20 coins and saves immediately.

### Not done yet (R4 UI)
- No Hint or Extra-moves buttons, level select, badge screen or star display; the logic and tests exist, the buttons do not.

### Verification
- `godot_console --headless --path . -s tests/run_tests.gd`: 108 passed, 0 failed.
- Emulator (Pixel_10a): cleared level 1 with no wasted taps -> "3 star(s), +25 coins"; force-stop and relaunch -> opens level 2 with Coins: 125 (save persisted). Undo coin spend and game-over flow with coins not re-checked on device.
- adb on the emulator went offline several times; two runs were discarded as invalid and repeated.

## 2026-11-01 — R1: move limits and game over

### Changed
- `GameController`: every tap on an arrow costs a move (blocked or clear); taps on empty cells are free. New `State` (PLAYING/WON/LOST), `moves_limit`, `moves_used`, `wasted_taps`, `moves_left()`, `lost` signal. A win on the last allowed move is a win. Undo refunds the removed arrow's move only and is disabled after win/loss. `start()` rejects a limit below the arrow count.
- Level schema bumped to version 2: `moves_limit` is required and validated against the arrow count. The 4 levels now use 100% slack (6, 10, 12, 16 moves). Version 1 files are rejected, not migrated (no v1 content exists besides this repo's own file).
- UI shows "Moves left / Arrows" and "Out of moves! Tap Restart."

### Fixed
- Each touch counted as two taps because `BoardView` handled both the touch and its emulated mouse click. Harmless before taps cost moves; now only the mouse event is handled. Found on the emulator (one tap showed 6 -> 4 moves left).

### Decisions applied (owner has not yet answered the open questions in `level-plan-100.md`; recommended defaults used)
- Empty-cell taps are free. Undo refunds one move and is free for now (coin cost arrives with the reward system, R2).

### Verification
- `godot_console --headless --path . -s tests/run_tests.gd`: 65 passed, 0 failed.
- Emulator (Pixel_10a), debug APK rebuilt: one blocked tap -> "Moves left: 5" of 6; 5 blocked taps -> "Moves left: 1"; 6th -> "Out of moves! Tap Restart."; Restart then the 3 clear taps -> "Cleared in 3 moves!".
- Note: Godot export prints "No project icon specified" as an error but still produces a signed APK; an icon is still to do before release.

### Known gap
- The game is declared lost only when moves hit 0, even if fewer moves remain than arrows (an already-unwinnable state). Left as the literal rule; an earlier "cannot win" check is an option.

## 2026-11-01 — Release 1 scope: 100 levels, move limits, rewards (docs only)

- Owner decisions (from chat): first release is 100 levels; layouts may be reused under a new name; every tap on an arrow is a move; a blocked tap wastes a move; limited moves cause game over; plan rewards and a leaderboard.
- Added `docs/level-plan-100.md` (rules, 10-world curve, reuse policy, rewards, save v2, leaderboard, milestones R1 to R8). It supersedes the scope of `level-plan-500.md`, which is now deferred.
- Departs from `plan.md` (no punishment for blocked taps in the MVP; no online leaderboard). `plan.md` unchanged. No code changes; the current build still has unlimited moves.

## 2026-11-01 — 500-level proposal (docs only)

- Added `docs/level-plan-500.md`: proposal for 500 levels in 10 worlds, seeded offline generator with solver validation, and a two-track structure. Key finding: under the MVP rules every solvable board takes exactly N moves for N arrows, so efficiency medals and "suboptimal move" difficulty from `plan.md` do not apply to the core rule.
- This departs from `plan.md` (about 40 levels; no procedural levels until generator validation) and is **not approved**. `plan.md` unchanged. No code changes.

## 2026-11-01 — Android emulator run

- Enabled ETC2/ASTC import in `project.godot` (required for Android export).
- Installed Godot 4.7.2 export templates locally; created a local `export_presets.cfg` (gitignored) for package `com.ranababu.arrowlock`, arm64-v8a + x86_64, no permissions.
- `godot_console --headless --path . --export-debug "Android Debug" build/arrowlock-debug.apk`: succeeded, signed with the Godot debug keystore (56 MB).
- Installed with `adb install -r` on the `Pixel_10a` emulator (x86_64, 1080x2424) and launched: Vulkan Mobile renderer, no errors in logcat.
- Manual check via `adb input tap`: level 1 renders correctly in portrait; tapping a blocked arrow flashes it red without changing state; tapping clear arrows removed all three and showed "Cleared in 3 moves!" with Next enabled and Undo disabled.
- Not tested: physical device, pause/resume, save persistence across restart, other levels, safe-area insets (board is not vertically centred between the title and buttons on this tall screen).

## 2026-11-01 — Initial implementation

### Added
- Godot 4 project scaffold (`project.godot`, portrait 540x960, mobile renderer, `.gitignore`).
- Rules engine (`scripts/core/`): `BoardState`, `MoveValidator` (ray-cast blocking), `PuzzleSolver` (greedy solver plus independent exhaustive DFS cross-check), `GameController` (tap, undo, restart, single-fire completion).
- Services (`scripts/services/`): `PuzzleRepository` (versioned JSON level loading with schema validation), `SaveService` (versioned local save, atomic write, safe fallback on corrupt data).
- Playable screen (`scenes/main.tscn`, `scripts/ui/`): code-drawn board, exit animation, blocked flash, Undo/Restart/Next, progress saved on completion.
- 4 hand-authored levels in `data/levels.json` (plan targets ~40).
- Test runner `tests/run_tests.gd`.

### Verification
- Installed Godot 4.7.2 via `winget install GodotEngine.GodotEngine`.
- `godot_console --headless --path . -s tests/run_tests.gd`: **55 passed, 0 failed**, exit 0. (The "Parse JSON failed" log lines are expected output from the negative tests.)
- `godot_console --headless --path . --quit-after 120`: main scene started with no errors or warnings. The UI was not looked at on screen; touch, layout and Android export are untested.
- Fix found by the solver: level 4 originally had two arrows facing each other and was unsolvable; arrow moved from (4,2) to (4,1). Also fixed a typed-array comparison in the test file.

### Notes
- No new dependencies. No deviations from `plan.md`.
