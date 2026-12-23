# Release

How Wardpaint is sold on Steam and what in that process needs the owner's accounts. The Steam
adapter has been run against the real Steam client with Valve's test app 480 in the shared
template (`tools\steam_check.cmd`); [steam-integration.md](steam-integration.md) lists what that
proved and what still needs the game's own app. Nothing has been run against Wardpaint's own
Steamworks app yet: it does not exist.

## Model

Premium game, 14.99 USD, Windows, Linux and Steam Deck. A free demo as its own Steam app. No
DLC, no in-game store, no microtransactions. Game code asks only:

```gdscript
if Platform.entitlements.is_full_game(): ...
if Platform.entitlements.is_demo(): ...
```

## Builds

```
tools\export.cmd          build\windows, build\linux               full game
tools\export.cmd demo     build\windows-demo, build\linux-demo     feature tag "demo"
```

The demo is the same project exported with `custom_features="demo"`; `is_demo()` is then
true. The demo content (gdd.md: levels 1 and 2, the time trial of level 1, listed in
`content/demo/demo.tres`) is limited in game code by `CampaignFlow.current()` (a `Campaign`
with the `DemoDef`), and every other campaign level file is left out of the demo export by
the preset's exclude filter, so the demo never ships content it must not reveal. A test
(`test/unit/demo_save_test.gd`) fails when a new campaign level is missing from that filter.

Export templates for 4.7.2 must be installed (Editor > Manage Export Templates). CI installs
them itself.

## Steam

### Needs the owner

- The Steam Direct fee for the app and the demo app, tax and bank data (the owner's choice
  of timing).
- Creating the app and the demo app (each gets an app id) and their depots.
- Store page texts and art, the content survey (honest answers: fantasy violence against
  creatures, no gore, horror themes), review by Valve.
- A build account login for SteamCMD (Steam Guard code on first login).

### Steps to a Steam build

1. `tools\fetch_godotsteam.cmd` (once per clone).
2. Set `GameConfig.STEAM_APP_ID`. No `steam_appid.txt` is needed: the adapter passes the id
   to `steamInitEx` and keeps the id Steam itself set when Steam starts the game, so the
   demo app works from the same code.
3. Start the game with Steam running. The log line must say `Platform: steam`.
4. `tools\steam_check.cmd` must end with 0 failed (change the names at the top of
   `tools\steam_check.gd` to the game's stats, achievement and leaderboard first).
5. `tools\export.cmd` puts the GodotSteam library and `steam_api64.dll` / `libsteam_api.so`
   next to the executable. They must be in the depot.

If the extension is missing, Steam is not running, or the game is started with `--no-steam`
(or `NO_STEAM=1`), the game uses `NullBackend` and still works.

### Achievements and stats

Defined in Steamworks with the API names below (content/achievements/*.tres, one
`AchievementDef` each; the rule of each kind is `AchievementRules`, unit-tested kind by
kind). `AchievementService.settle` sends the stats counted since the last call
(`add_stat_int`), unlocks every achievement whose rule now holds and calls `store_stats()`:
at every checkpoint, at the level end and when the player leaves a level; never every frame.
Without Steam an unlock shows as a toast (Steam shows its own popup). Stats are loaded by the
Steam client before the game starts. "Now" means a player can earn it in the current build;
the rest wait for their levels or bosses and need no code when those arrive.

| API name | Name | Condition | Reachable |
|---|---|---|---|
| `ACH_ALL_SKETCHES` | The Painter's Book | Find all ten lost painter's sketches. | when its levels exist |
| `ACH_AXE_ONLY` | Shepherd's Axe | Finish a level using no weapon but the axe. | now |
| `ACH_BEAT_GHOST` | Faster Than Your Shadow | Beat the ghost of your personal best in a time trial. | now |
| `ACH_BURN_100` | Hundred Fires | Set 100 creatures burning with sun wards. | now |
| `ACH_C1_BOSS_CLEAN` | The Bell Rings Clean | Beat the Old Striga in the Belfry without being hit by her bell curse. | when its levels exist |
| `ACH_C1_HOLLOW_NIGHT` | Chapter 1: Hollow Night | Finish chapter 1 on Hollow Night or harder. | when its levels exist |
| `ACH_C1_NIGHT_WATCH` | Chapter 1: Night Watch | Finish chapter 1 on Night Watch or harder. | when its levels exist |
| `ACH_C1_PAR` | Chapter 1: Under Par | Beat par in every level of chapter 1. | when its levels exist |
| `ACH_C1_PILGRIM` | Chapter 1: Pilgrim | Finish chapter 1 on Pilgrim or harder. | when its levels exist |
| `ACH_C1_SECRETS` | Chapter 1: Every Corner | Find every secret of chapter 1. | when its levels exist |
| `ACH_C1_SHEPHERD` | Chapter 1: Shepherd | Finish chapter 1 on Shepherd or harder. | when its levels exist |
| `ACH_C2_BOSS_CLEAN` | Out of Reach | Beat the Vodník of the pond without being caught by his hook. | when its levels exist |
| `ACH_C2_HOLLOW_NIGHT` | Chapter 2: Hollow Night | Finish chapter 2 on Hollow Night or harder. | when its levels exist |
| `ACH_C2_NIGHT_WATCH` | Chapter 2: Night Watch | Finish chapter 2 on Night Watch or harder. | when its levels exist |
| `ACH_C2_PAR` | Chapter 2: Under Par | Beat par in every level of chapter 2. | when its levels exist |
| `ACH_C2_PILGRIM` | Chapter 2: Pilgrim | Finish chapter 2 on Pilgrim or harder. | when its levels exist |
| `ACH_C2_SECRETS` | Chapter 2: Every Corner | Find every secret of chapter 2. | when its levels exist |
| `ACH_C2_SHEPHERD` | Chapter 2: Shepherd | Finish chapter 2 on Shepherd or harder. | when its levels exist |
| `ACH_C3_BOSS_CLEAN` | First Morning | Beat Morena without being touched by her frost breath. | when its levels exist |
| `ACH_C3_HOLLOW_NIGHT` | Chapter 3: Hollow Night | Finish chapter 3 on Hollow Night or harder. | when its levels exist |
| `ACH_C3_NIGHT_WATCH` | Chapter 3: Night Watch | Finish chapter 3 on Night Watch or harder. | when its levels exist |
| `ACH_C3_PAR` | Chapter 3: Under Par | Beat par in every level of chapter 3. | when its levels exist |
| `ACH_C3_PILGRIM` | Chapter 3: Pilgrim | Finish chapter 3 on Pilgrim or harder. | when its levels exist |
| `ACH_C3_SECRETS` | Chapter 3: Every Corner | Find every secret of chapter 3. | when its levels exist |
| `ACH_C3_SHEPHERD` | Chapter 3: Shepherd | Finish chapter 3 on Shepherd or harder. | when its levels exist |
| `ACH_FIRST_TRIAL` | Against the Clock | Finish a time trial. | now |
| `ACH_LAST_LANTERN` | The Last Lantern | Finish The Last Lantern. | now |
| `ACH_LONG_NIGHT` | The Longest Night | Put 1,000 creatures to rest. | now |
| `ACH_NO_DEATH` | Unbroken Night | Finish a level without dying. | now |
| `ACH_NO_PAINT` | Dry Brush | Finish a level without painting a single ward. | now |

Stats (type INT, "increment only", set in Steamworks): `creatures_slain`,
`creatures_burned`, `wards_painted`, `levels_finished`, `secrets_found`, `deaths`
(`StatTally`).

### Leaderboards (time trials)

- One board per level, named `time_<level id>` (for example `time_last_lantern`). The game
  declares each one ascending with display "time in milliseconds" (`define_board`), so the
  first upload creates it that way through `findOrCreateLeaderboard`; a board made by hand
  in Steamworks must also be **ascending**, client writes allowed. A board found with the
  other order is logged as an error and listed by `SteamBackend.misordered_boards()`.
- Code: `TrialBoard.submit` sends `submit_score(board, milliseconds, details)` with details
  `[build number, difficulty]` (build 1.2.3 is 10203), then `fetch_around_player(2, 2)` for
  the results card; `fetch_top` and `fetch_friends` exist for a board screen. Answers arrive
  on `score_submitted` and `leaderboard_received`.
- A time under a third of par is not sent and is logged (plausibility check).
- When a level changes so much that old times are unfair, the board is reset in Steamworks
  and the build number in details tells old entries apart.
- Client-written scores can be cheated; no prizes are attached to them.
- Without Steam, `NullBackend` keeps local boards in `user://platform_local.json`, ascending
  for boards declared so.

### Rich presence and the store page

- `RichPresence` sets `steam_display` to `#Menu`, `#Campaign` ("Chapter 1 - The Last
  Lantern"), `#TimeTrial` ("Time trial - The Last Lantern") or `#Level` (a level outside
  the campaign), with the params `chapter` and `level`; each level has a `#Level_<id>`
  token. Upload `ci/steam/rich_presence_english.vdf` and `_slovak.vdf` in Steamworks >
  Rich Presence. They are generated from `locale/strings.csv` by
  `tools\rich_presence_tokens.cmd`; a test fails when they are stale.
- The demo's end card calls `open_store_page(full_game_app_id)`.

### Demo

- Created as its own app in Steamworks ("Associated Packages & DLC" > add demo).
- Uploaded with `ci/steam/app_build_demo.vdf`.
- The demo save carries over on one computer: both builds read and write
  `user://save.json` in the same folder (`application/config/use_custom_user_dir` with
  `custom_user_dir_name="Wardpaint"`, no feature override, the same for every preset), in
  the same format. Finishing level 2 in the demo saves the run at The Granary's start and the
  records; a full install continues there. Tested with a fixture written by the demo's own
  code path (`test/fixtures/saves/demo_end_v3.json`).
- Between computers, owner configuration in Steamworks, not code: Steam Cloud is stored per
  app id, so the demo app's cloud copy of `save.json` is not the full game's. Either give the
  demo app the same Auto-Cloud settings and check in the Steamworks documentation and with a
  real upload whether a demo can share the parent app's cloud storage, or accept that the
  carry-over works on the same machine only (the common case: the player installs the full
  game where they played the demo). Nothing in the game pretends otherwise.
- The end card's Wishlist button calls `open_store_page(GameConfig.STEAM_APP_ID)`: the full
  game's id, never the demo's own. Without Steam it shows a toast instead.

### Cloud saves

Steam Auto-Cloud, no code: enable it, set a quota (1 MB is plenty), add a root for Windows
(`WinAppDataRoaming`, sub directory `Wardpaint`, pattern `save.json`) and Linux
(`LinuxXdgDataHome`, sub directory `Wardpaint`, check the real path with a Linux build first).
Sync `save.json` only: settings stay per machine and `.bak` files are local.

### SteamPipe upload

```
tools\export.cmd
tools\export.cmd demo
steamcmd +login <build_account> +run_app_build <full path>\ci\steam\app_build.vdf +quit
steamcmd +login <build_account> +run_app_build <full path>\ci\steam\app_build_demo.vdf +quit
```

Replace the placeholder ids in `ci/steam/*.vdf` with the real app and depot ids first.
`SetLive` is empty on purpose: the build is uploaded, set live on a beta branch by hand,
tested from the Steam client, and only then moved to `default`.

### Steam Deck

Verified needs (Valve's checklist): full controller support with the default configuration,
glyphs that match the device, the smallest text at least 9 px at 1280x800, no launcher, the
on-screen keyboard for any text entry, and a playable frame rate at the default settings.
The game has no text entry. Test layout with `tools\autoplay.cmd 1280x800`, input and
performance on a real Deck (plan.md, milestones 1 and 6).
