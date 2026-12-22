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
true. The demo content (gdd.md: levels 1 and 2, the time trial of level 1) is limited in game
code by `is_full_game()`, and the other levels are left out of the demo export by the preset's
exclude filter, so the demo never ships content it must not reveal.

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

Defined in Steamworks with the same API names as constants that the game adds to
`GameConfig` together with the code that unlocks them (gdd.md lists about 30). Code:
`unlock_achievement(id)`, `add_stat_int`, then `store_stats()` at level end and at
checkpoints, never every frame. Stats are loaded by the Steam client before the game starts.

### Leaderboards (time trials)

- One board per level, named `time_<level id>` (for example `time_c1_l1`), created in
  Steamworks with sort order **ascending** (lower time is better), display type "time in
  milliseconds", client writes allowed.
- Code: `submit_score(board, milliseconds, details)` with details `[build number,
  difficulty]`, `fetch_top`, `fetch_around_player`; answers arrive on `score_submitted` and
  `leaderboard_received`.
- When a level changes so much that old times are unfair, the board is reset in Steamworks
  and the build number in details tells old entries apart.
- Client-written scores can be cheated; no prizes are attached to them.
- Without Steam, `NullBackend` keeps local boards in `user://platform_local.json`. It sorts
  descending today; the time trial milestone adds the ascending flag with its test.

### Rich presence and the store page

- `set_rich_presence("steam_display", "#Level")` with tokens defined in Steamworks > Rich
  Presence for each chapter and level, so friends see "Chapter 1 - The Granary".
- The demo's end card calls `open_store_page(full_game_app_id)`.

### Demo

- Created as its own app in Steamworks ("Associated Packages & DLC" > add demo).
- Uploaded with `ci/steam/app_build_demo.vdf`.
- The demo save carries over: same Auto-Cloud root and file name as the full game.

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
