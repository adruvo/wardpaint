# Steam integration

Wardpaint talks to Steam through the GodotSteam GDExtension. This page says what is in the
repository, what was checked against a running Steam client and what could not be checked.

## What is used

| Piece | Version | Where |
| --- | --- | --- |
| GodotSteam GDExtension | 4.24 (Steamworks SDK 1.65, Godot 4.4 or newer) | `addons/godotsteam/` |
| Steam singleton | class `Steam` | used only by `src/platform/steam_backend.gd` |

Game code never sees any of it. It asks `Platform.backend` (`PlatformBackend`). The shared
template also had lobbies, Steam networking, DLC and an item store; a single-player premium
game needs none of them, so they were removed here.

## Binaries are fetched, not committed

`addons/godotsteam/` in git holds only `godotsteam.gdextension` and GodotSteam's MIT
`license.md`. The libraries are ignored by git and downloaded by a script:

```
tools\fetch_godotsteam.cmd        Windows (also called by export.cmd and steam_check.cmd)
sh tools/fetch_godotsteam.sh      Linux, used by CI
```

Both download the pinned GodotSteam release archive, compare its SHA-256 with the pinned
value and copy `win64/` and `linux64/` into `addons/godotsteam/`.

Why: GodotSteam itself is MIT, but `steam_api64.dll` and `libsteam_api.so` are Valve's. The
Steamworks SDK Access Agreement allows distributing the redistributables "along with the
Licensee Software in object code form"; a public source repository is not a game build, so
that permission does not clearly cover it. Shipping the two files inside an exported game is
what the agreement allows, and the export does that.

To update GodotSteam: change the version and checksum in both fetch scripts, run
`tools\fetch_godotsteam.cmd --force`, run `tools\steam_check.cmd`, and check the method list
at the end of this page against the new release.

A clone without the binaries still runs: Godot prints three "GDExtension dynamic library not
found" errors at start and the game uses `NullBackend`.

## How the backend is chosen

`PlatformFactory.create()` returns `SteamBackend` only when all of this holds, else
`NullBackend`:

1. the extension is loaded (class and singleton `Steam` exist);
2. the game was not started with `--no-steam` (before or after `--`) and the environment
   variable `NO_STEAM` is not `1`;
3. `Steam.steamInitEx(app_id, false)` answers status 0. With Steam not running the status is
   2 and the log says `Steam not used: ...`.

The app id is `GameConfig.STEAM_APP_ID` (480, Valve's test app, until the real one exists).
GodotSteam puts it into the process environment itself, so no `steam_appid.txt` is needed
for development runs (the file stays in `.gitignore`; never ship one). When Steam starts the
game, Steam has already set `SteamAppId`; the backend then passes 0 so the id Steam chose is
kept. That is what makes the demo, a separate Steam app, work from the same code.

All `tools\*.cmd` scripts set `NO_STEAM=1` (in `tools\_godot.cmd`), so tests, screenshots and
benchmarks never touch a real Steam account. Only `tools\steam_check.cmd` turns Steam on.

## What was verified against the real Steam client

`tools\steam_check.cmd` runs the game's own `Platform` autoload headless against the running
client with app 480 (Spacewar). The adapter code kept here is the template's, which was
checked on 2026-12-12 with GodotSteam 4.24, Godot 4.7.2 on Windows. Wardpaint's adapter
with the milestone 2 calls was run on 2026-12-23 (GodotSteam 4.24, Godot 4.7.2, Windows):
12 passed, 0 failed, 2 not checkable (upload without an own score, overlay).

| Step | Calls proven (template run) |
| --- | --- |
| init | `steamInitEx(480, false)` status 0, no `steam_appid.txt` |
| identity | `getSteamID`, `getPersonaName` give values (never printed) |
| stats | `getStatInt` / `setStatInt` on `NumGames`, `getStatFloat` / `setStatFloat` on `FeetTraveled`, `storeStats`; write, store and reload work without `requestCurrentStats` |
| achievement | `setAchievement`, `getAchievement`, `clearAchievement` on `ACH_WIN_ONE_GAME` (cleared again, not stored) |
| rich presence | `setRichPresence` true, `clearRichPresence` |
| leaderboards | `findLeaderboard("Feet Traveled")` with `leaderboard_find_result`, `downloadLeaderboardEntries` global and around the user with `leaderboard_scores_downloaded` |
| leaderboards (2026-12-23) | `findOrCreateLeaderboard("Feet Traveled", 2, 1)` finds the existing board, `getLeaderboardSortMethod` reads its order (descending, as declared), `downloadLeaderboardEntries` with type 2 (friends) answers |
| shutdown | `storeStats`, `steamShutdown` |

The Spacewar stats are increment only; the check writes the current value back by default,
and `tools\steam_check.cmd --write-stats` raises them on purpose.

## What could not be verified on app 480

| Not verified | Why | How to verify later |
| --- | --- | --- |
| `uploadLeaderboardScore` and `leaderboard_score_uploaded` | The test account has no Spacewar score, and creating a public entry is not harmless | Wardpaint's own app with a `time_c1_l1` board |
| Ascending boards (lower time first), creating a board | App 480 has fixed boards; creating one there is not harmless | Own app: the first time trial upload creates `time_<level id>` ascending |
| `activateGameOverlayToStore` | The overlay exists only when Steam starts the game; in development runs the store page opens in the browser | Start the build from the Steam library |
| Demo app id from Steam | Needs own app ids | Own app and demo app |

Everything in this table is implemented from the GodotSteam 4.24 source and class reflection
and covered by unit tests against `FakeSteam`, which mirrors those signatures. It is not
proven against Steam.

## Facts learned while building the adapter

- `leaderboard_score_uploaded` sends a bool.
- Leaderboard `details` come back only when the property `leaderboard_details_max` is set.
- There is no `requestCurrentStats` since SDK 1.61; stats are ready after init.
- `steamShutdown` is called on exit, also for `get_tree().quit()`.
- `FakeSteam` answers in `run_callbacks()` like Steam, not inside the request call.
- `findOrCreateLeaderboard` finds an existing board as it is, whatever order is passed; the
  order only applies to a board it creates. So the adapter reads the order back with
  `getLeaderboardSortMethod` and logs a mismatch instead of trusting the call.
- The Steam overlay shows its own achievement popup; the game shows a toast only offline
  (`notifies_unlocks()`).

## GodotSteam calls the adapter makes

For checking against a new GodotSteam release:

`steamInitEx(app_id, embed_callbacks) -> {status, verbal}`, `steamShutdown`, `run_callbacks`,
`getSteamID`, `getPersonaName`, `getFriendPersonaName(steam_id)`, `setAchievement(name)`,
`getAchievement(name) -> {ret, achieved}`, `clearAchievement(name)`, `setStatInt`,
`getStatInt`, `setStatFloat`, `getStatFloat`, `storeStats`, `findLeaderboard(name)`,
`findOrCreateLeaderboard(name, sort_method, display_type)` (sort 1 ascending, 2
descending; display 1 numeric, 3 time in ms; used for boards declared with
`define_board`), `getLeaderboardSortMethod(handle)` (the order check),
`uploadLeaderboardScore(score, keep_best, details, handle)`,
`downloadLeaderboardEntries(start, end, type, handle)` (type 0 global, 1 around the user,
2 friends), property `leaderboard_details_max`,
`isOverlayEnabled`, `activateGameOverlayToStore(app_id, flag)`,
`setRichPresence(key, value)`, `clearRichPresence`.

Signals: `leaderboard_find_result(handle, found)`,
`leaderboard_score_uploaded(success: bool, handle, score: Dictionary)`,
`leaderboard_scores_downloaded(message, handle, entries: Array)`.
