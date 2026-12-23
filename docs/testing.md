# Testing

How a shooter is tested here, from fast to slow. What exists today is marked **(exists)**;
the rest is built with the systems it tests (plan.md). Nothing merges red. A bot proves that
content can be finished and measures length; a bot does not prove fun, people do.

| Layer | Command | What it proves | In CI |
|---|---|---|---|
| Lint and type check **(exists)** | `tools\lint.cmd` | Format, style, every script compiles with unsafe code as errors | yes |
| Unit tests **(exists)** | `tools\run_tests.cmd --headless` | Rules: motor, weapons, damage, wards, AI brains, saves, settings, platform | yes |
| Content validation **(exists for level 1)** | same suite | Every weapon, creature, ward, level and encounter resource is valid and its references exist | yes |
| Integration tests **(exists)** | same suite | Systems together in real scenes: menus, level 1 loads, pickups, the gate and its ward, the locked door and key, checkpoint and continue, a shotgun hit through real physics, the axe breaking boards, the time trial restart | yes |
| Determinism test | same suite | A recorded input stream re-simulates to the same state hashes | yes |
| Coverage report **(exists)** | `tools\coverage_report.cmd` | Every non-view class is named in a test | yes |
| Bot playthroughs **(exists)** | `tools\bot.cmd [level json or trial]` | Every level can be finished; time, deaths, ammo and limewash curves | yes, level 1 |
| End-to-end run **(exists)** | `tools\e2e.cmd` | Menu, new game, level, checkpoint, save, quit, load, continue, finish, results | yes |
| Visual playtest **(exists)** | `tools\autoplay.cmd [WxH] [smoke or level]` | The real game with real input events; screenshots of every screen | yes (informs) |
| Golden UI shots | `tools\golden.cmd` | HUD and menus match approved images within a tolerance | yes, on the CI renderer |
| Performance bench **(exists)** | `tools\level_bench.cmd [quality] [WxH]`, `tools\bench.cmd` | Frame time, draw calls and memory of a fixed scene | trend in CI, budgets on a Deck |

## Lint and type check (exists)

`gdformat --check`, `gdlint` (rules in `.gdlintrc`, line length 100) and
`tools/check_scripts.gd`, which compiles every script with `untyped_declaration`,
`unsafe_property_access`, `unsafe_method_access`, `unsafe_cast` and `unsafe_call_argument` as
errors. Needs `pip install "gdtoolkit==4.5.0"`.

## Unit tests (gdUnit4, exists)

```
tools\run_tests.cmd --headless                              all tests, no window (CI mode)
tools\run_tests.cmd --headless res://test/unit/save_store_test.gd
```

Exit code 0 means all passed. Milestone 3 campaign and demo: 588 tests (unit and integration
together); milestone 2b had 553.
2a brought the arsenal (spin-up, ammunition per shot, the design table, weak points),
things in flight (nails, salt pots, bounce, splash through no wall, creature shots slowed
by difficulty and knots), the knot, the star and the counters, the difficulty levels with
their spawn masks and save migration, and nails through the real physics in level 1. 2b
adds the time trial (par rule, plausibility, ascending local boards, `TrialBoard`, ghost
format 2), input recordings and determinism, every achievement kind, the stat tally and
`AchievementService` on `NullBackend` and `FakeSteam`, the 30 achievements and 3 chapters
as content, rich presence and its token files, `findOrCreateLeaderboard` and the order
check, and every milestone 2 setting (default, save and load, clamping, reset, applied at
once, every settings row translated, tabs by key, pad shoulder and mouse).
The mora and the vodník add their brains (keyhole, star, pounce, pin;
jet arc, salt, hook, washing wards), soul pots, smear by climbers, the low arc, the held
player, their particle kits and the veil's light share, and three scenes in the proving
yard (`test/integration/creatures_test.gd`: a pot shot through the real physics, a pin
broken by a shot, a climb over a wall).
their spawn masks and save migration, and nails through the real physics in level 1.
With the bludička, the striga and the alpha wolf: 440 tests, adding hovering and shying,
homing sparks and the side step that beats them, the shield, nails pinning to walls,
keeping distance, perches and leaps, erasing with its interruption and cooldown, curse bolt
arcs and slow patches, the leader rules of a pack, and the three set pieces in the proving
yard with real bodies (`test/integration/arena_creatures_test.gd`).
Reports go to `reports/`.

What the shooter adds, all against sim classes without a level running:

- `PlayerMotor`: time to top speed, stop time, air control, jump height and apex time,
  coyote time and jump buffer windows, slide burst and cooldown, strafe-jump cap. Each number
  in gdd.md has a test that fails when the number drifts.
- Weapons: pellet count and spread pattern from a seeded `SimRng`, falloff curve, refire,
  ammo use, weak points, pierce, splash radius.
- Wards: placement rules, cost and the limewash floor refill, the 3-ward limit, burn ticks,
  bind slow, star charges, erase and wash, boss half strength.
- AI: each `Brain` state on its own with a fake perception; the attack token limit (never more
  than 3 attackers); wolves circle before lunging; the striga chooses the nearest ward; flee
  thresholds. Runs on `GridWorldQuery`, thousands of ticks per test in milliseconds.
- Encounters: waves follow difficulty masks; intensity rises and falls.
- Run: checkpoint snapshot written and restored, unknown ids ignored and logged, timer.
- Save: every format version has a fixture **(exists)**; migrations tested step by step.
- Campaign rules **(exists)**: `Campaign` order, `after`, demo limits, open levels and time
  trials; `RunCarry`; `Loadout` (`campaign_test.gd`). The demo save (`demo_save_test.gd`):
  the demo's code path writes the committed fixture, the full game continues it, both builds
  share the user folder, the demo presets exclude every non-demo level.

Rules (exists): tests are typed; never touch real user files (`Settings.use_path`,
`Save.use_path` with a temp dir); scene runner suites set reduced motion; no test is ever
skipped or weakened to pass.

## Content validation

One suite loads every resource under `content/` and checks: ids unique and stable, numbers
in range, every referenced scene, sound and motif exists, every encounter's spawn markers
exist in its level scene, every level has its 3 secrets and a sketch, every translation key
used by content exists in English and Slovak. A content mistake fails CI, not a playtest.

## Integration tests

Scene runner suites that load real scenes headless:

- Menus **(exists)**: focus order, keyboard and pad navigation, settings apply live,
  rebinding, the quit dialog; Continue only for a run this build can play, the chapter screen
  (open, close, focus to the time trial and back, a level from it asking before it replaces
  the run, levels without a layout file not listed: `menu_navigation_test.gd`,
  `chapter_screen_test.gd` with a campaign made for the test, demo rows included).
- Campaign **(exists)** (`campaign_flow_test.gd`, real level scene, scene changes recorded
  instead of `SceneRouter`): the results card's Continue saves the carried run and launches
  the next level, which starts with the carried kit; the last built level goes to the menu
  and keeps the run; the demo ends on its card (wishlist without Steam toasts, Escape goes to
  the menu); a time trial leaves the run alone; a layout's `loadout` arms a fresh start, a
  restart after death and a time trial, and a carried run keeps the more of each.
- Level smoke per level: the scene loads, the navigation mesh is baked, every spawn marker
  has a path to the player start, every key opens its door, the exit trigger ends the level.
- Weapon and ward in a test arena: a scripted player fires at a creature body and the sim
  receives the hit; a ward painted on a doorway burns a creature that is driven through it.
- Creatures in the proving yard **(exists for the mora and the vodník)**: a revolver shot on
  a soul pot opens it and staggers him; the mora comes out, pins the player and a shot
  throws her off; her body climbs a wall in its way and goes over it.

## Determinism test

**(exists)** `InputRecorder` saves the `TickInput` stream and a state hash every 60 ticks.
`test/unit/input_recorder_test.gd` plays a scripted sim-only run (`ReplayWorld` in
`test/fixtures/replay_world.gd`: the motor on flat ground, weapons, nails in flight, a sun
painted on the ground, two wolves and a bubák on `GridWorldQuery`) twice and asserts
identical hashes, checks a different seed is caught at a hash tick, and replays the three
committed recordings in `test/fixtures/replays/` (30 s each) to catch accidental changes
to rules. A deliberate rule change re-records them with `tools\record_replays.cmd` in the
same commit, with a note.

## Bot playthroughs

`tools/bot.gd` **(exists)** with `tools/bot/bot_pilot.gd` plays a real level scene with real
input actions (move actions pressed with strength, presses as input events, never
teleporting):

- It follows the route of waypoints in the level's layout (`bot_route` in
  content/levels/<id>.json) with navigation mesh paths between them, jumps where the route
  says (and when it is stuck), opens doors, picks up keys.
- It aims with a perfect-information aimer limited to human-like turn speed and reaction time
  (180 ms), uses wards at authored choke points and when a pack is near.
- It reports: finished or not, time, deaths, damage taken per arena, ammo and limewash over
  time, secrets missed. A level that the bot cannot finish on Shepherd fails.
- Run per level on every difficulty before a chapter milestone; the length table in gdd.md is
  checked against bot time x 1.6 and against real playtests. `tools\bot.cmd [level]
  [difficulty]` takes the difficulty id as its second argument (`pilgrim`, `shepherd`,
  `night_watch`, `hollow_night`; Shepherd when left out).
- The bot carries every weapon it has picked up and chooses by range and crowd
  (`BotArms`): salt pots into a crowd, the rifle at range, the crank and the revolver in
  between, the shotgun close; it lifts its aim for the sling's arc. Wall feelers steer it
  off walls and fences it would otherwise scrape along. Route steps can choose a ward
  shape (`ward_slot`) before painting.
- Milestone 1 result, level 1 on Shepherd, final bot: four full runs finished in 356.2,
  407.7, 468.8 and 479.4 s (random seeds), no deaths, 146 to 150 of 159 creatures killed
  (the rest fled or never left their pack), 6 wards painted, 88 route steps, secrets missed
  3 (the route does not look for them). Time trial runs (fixed seed): 379.3 to 431.2 s, so
  par is 410 s (fastest plus 30 s). Bot time x 1.6 is 9.5 to 13 minutes against the 16
  minutes gdd.md plans for level 1: the level is long enough in content, the bot plays it
  faster than a first-time player; the planned length is still to be checked with people.
- Milestone 2a, level 1 with spawn masks, final bot: Pilgrim finished in 504 s (119 of 129
  creatures), Shepherd 455 s (149 of 159), Night Watch 388 s (158 of 169), all without a
  death. Hollow Night does not finish: two runs timed out at 1200 s (21 and 2 deaths), the
  bot with only the axe and the shotgun of level 1 is overrun by the wolf packs at double
  damage. This is the level meant not to be a first play; whether a person can finish it
  is still to be checked, and the bot needs pack tactics (wards in front of a pack) first.
- Milestone 2b, Hollow Night diagnosed: the bot was not overrun, the fights stalled. Six
  more timed-out runs (0 to 18 deaths) all ended with creatures that could not end the
  fight: wolves that lost sight orbited a ring point behind a wall, any creature that lost
  its lead went idle, was alerted again at once and stood still for good (idle, alert,
  chase, idle every tick), and a walker could be held on its way round a ward. Three AI
  rules fixed it, none of them a difficulty number: a circling wolf out of sight for 1.5 s
  closes in along the path (`CircleState`), a creature that lost its lead follows the
  player's trail while they are within 40 m (`Perception.follow_scent`), and a detour that
  gains nothing for 2 s is given up for 4 s (`WardDetour`). After the fix, with the gdd.md
  numbers unchanged (200 % damage, Hollow Night spawns, 150 % limewash, no floor refill):
  Hollow Night finished in 949.8 s with 8 deaths and 844.7 s with 6 deaths; Shepherd
  468.1 s without a death. Target for Hollow Night, checked by the bot before each
  milestone: the bot (180 ms reaction, human turn speed, no pack tactics, no secrets)
  finishes level 1 within 1200 s with 3 to 12 deaths; fewer than 3 means it is too easy
  for its name, more than 12 or a time out is a balance or AI bug to look into. Night
  Watch and Shepherd stay at no death. A timed-out run now names each creature still in
  the fight with its state, whether the bot could see it, where it was going and whether
  it was going round a ward. A later CI end-to-end run timed out on a fourth stall: a wolf of a
  broken pack held against a fence ran on the spot for good; a broken pack's wolf that
  gains less than 1 m in 3 s is now cornered and fights to the end (`FleeState`). Another CI run left the bot fighting
  bubáks it could see but not hurt (on the far side of the locked upper gate) until the
  time out; a target that loses no health in 10 s of fighting is now left alone for 20 s
  (`BotHarmWatch`). Three end-to-end runs in a row passed after it.
- The end-to-end run passed twice in a row on the final build (one death in the pack fight
  on purpose, restart at the lodge, then the whole level).
- When it waits for a fight to end and nothing is in sight, the bot walks to the nearest
  creature still in the fight, as a player would, along the navigation mesh (straight when
  the mesh does not reach); a run that times out names where the bot stands and the
  creatures still fighting.

## End-to-end run

`tools/e2e.gd` **(exists)**, headless with `--fixed-fps 60`: main menu, new game on Shepherd, level 1
start, walk to the first checkpoint with the bot, save, quit to menu, continue, check the
restored state (health, ammo, opened doors, killed spawns), one real death (the bot stands
still in the wolf fight) with the restart from the checkpoint timed (1.4 s of game time,
limit 3 s), finish the level, check the results card numbers (the deaths counted must
match the deaths the bot saw: it can die again in a later fight), the save record and the
run carried to level 2's start; Continue then starts level 2 with the carried weapons when
its layout is in the build (pause, quit to the menu) or goes to the menu; the chapter screen
shows level 1's time trial open.
Exit code 0 and `E2E OK`. Runs in CI.

## Visual playtest and golden shots

`tools/autoplay.gd` **(exists)** walks the real game with key and pad events and saves PNG
files of every screen to `out/autoplay/` at the size given (`tools\screenshots.cmd` does
1920x1080, 1280x800 and 2560x1080). The shooter adds: the busiest moment of each level
(a scripted fight), and frame sequences of the central moment (a ward burning a pack) that a
person looks at as a contact sheet. A person opens the files and checks them with the
screenshot checklist in art-bible.md.

The `level` scenario **(exists)** (`tools\autoplay.cmd 1920x1080 level`, fixed 60 fps) starts
level 1 from the menu with Enter, lets the bot play it in a real window, opens and closes the
pause menu, and saves a still every 3 s plus frame sequences of every frame after the first
shots, axe swings, kills, the first ward and the first hit taken. `tools\contact_sheet.py`
turns a sequence into one sheet. Under a script the mouse is not captured, so the real
cursor cannot turn the camera.

The `campaign` scenario (`tools\autoplay.cmd 1920x1080 campaign`, also at 1280x800) seeds a
run and a finished level in memory and shoots the menu with Continue and Chapters, the
chapter screen as the build lists it, the same screen with all four levels of chapter 1 for
a layout check, the demo's chapter screen and the demo end card (`AutoplayCampaign`).

The `arena` scenario (`tools\autoplay.cmd 1920x1080 arena`, fixed 60 fps) plays the proving
yard (content/levels/arena.json): the bot picks up every weapon and ward, fights five set
pieces each made for one weapon (the route's `weapon` field), paints a star and a knot, and
the run fails unless every weapon fired. Then `tools/arena_counters.gd` shows the counters
through the ward field (a striga's erase with its recede, a vodník's wash, a mora's smear
on a wall) and switches the difficulty to Hollow Night, checking the run keeps Shepherd as
the lowest played. Sheets of each weapon's first shots, salt bursts and every counter
stage are saved.

Golden shots: HUD states and menus rendered at fixed sizes on the CI renderer (lavapipe
Vulkan under xvfb) and compared with approved images by a per-channel tolerance and a
changed-pixel budget. Updated only together with a reviewed screenshot. Golden shots catch
layout regressions; they never replace a person looking.

## Performance bench

Today **(exists)**: `tools/bench.gd` spawns N pooled sprites and prints average, p95 and
worst frame time with draw calls and memory. Reference on a desktop PC with a mid-range GPU,
5000 objects: about 3.3 ms average (template measurement).

The level bench **(exists)**, `tools/level_bench.gd`: level 1 at a quality preset, the player
in the pasture (the busiest arena) with 24 creatures kept alive and alerted around them (wolf
packs and bubáks, topped up as the shotgun kills them), the camera turning a full circle every
20 s and the shotgun firing, 5 s warm-up and 60 s measured, vsync off, the player cannot die.
It prints average, p95, p99 and worst frame time, CPU and GPU render time, draw calls,
primitives, memory and VRAM, and writes every frame to `out/bench/<quality>.csv`. Budgets are in architecture.md; the
numbers measured on a Steam Deck are recorded in the table below per milestone. In CI the
bench runs on a software renderer and only shows a trend.

The "all creatures" bench **(exists)**, `tools\creature_bench.cmd [quality] [WxH]
[kind,kind]`: the same scene and measurement with every creature kind of the game in the
ring in turn (packs for the pack hunters); the third argument keeps only the named kinds,
to find which one costs. Both benches also write the process and physics time of each
frame to the csv. Its first runs found two costs that a level with many of one creature
would have hit: every walker looked for a way round the level's wards with up to twenty
path queries at once, all on the same tick (9 ms per vodník, 200 ms frames with 24 of
them; now only wards a detour could reach are looked at, the points are tried shortest
first, a look with no way round waits 2 s and creatures spread their looks over the
ticks), and every mora walked the whole scene tree for lights once a second, all on the
same frame (70 ms; now one shared list). The bludička's sparks and the vodník's water jet
built new meshes, materials and particles for each throw (50 to 500 ms frames); both now
build them once and share them.

| Date | Build | Scene | Device | p95 ms | Worst ms | Draw calls | Notes |
|---|---|---|---|---|---|---|---|
| 2026-12-22 | milestone 1 | level 1 pasture, 24 creatures | development PC (Ryzen 7 5800X, RTX 3070 Ti), Deck preset, 1280x800 window | 9.12 (avg 6.08, p99 10.60) | 19.57 | 403 | Not a Deck. GPU render 1.76 ms, render CPU 0.82 ms: the rest of the frame is game code and physics, so the Deck's slower CPU is the risk. The device measurement is an owner gate (plan.md). |
| 2026-12-22 | milestone 1, full level 1, new ornament, lanterns, view models | level 1 pasture, 24 creatures | same PC and preset | 30.25 (avg 18.65, p99 37.33) | 95.88 | 457 | Not a valid budget reading: about 20 other Godot processes from other work were running. GPU render 2.80 ms (was 1.76), render CPU 3.67 ms, 1.24 M primitives: the full level puts more houses and props in view. Re-run on a quiet machine before judging the budget. |
| 2026-12-22 | milestone 1 | same | same PC, High preset, 1920x1080 window | 12.56 (avg 8.50, p99 15.68) | 26.08 | 415 | GPU render 5.36 ms |
| 2026-12-23 | milestone 2b, all seven creature kinds | all creatures bench: level 1 pasture, 24 creatures of every kind | same PC, Deck preset, 1280x800 window | 16.15 (avg 11.78, p99 18.56) | 43.70 | 824 | Not a valid budget reading: about 10 other Godot processes were running. GPU render 1.77 ms, render CPU 1.80 ms; one frame over 33 ms in 60 s after the fixes (sparks, water jet, ward detours, mora lights shared or spread). |
| 2026-12-23 | same | same | same PC, High preset, 1920x1080 window | 15.79 (avg 12.74, p99 17.45) | 35.04 | 839 | Same caveat. GPU render 3.75 ms |

## CI

`.github/workflows/ci.yml` **(exists)** on every push to `main` and every pull request:

1. `gdformat --check`, `gdlint`;
2. import, type check, all tests headless, coverage report;
3. export Windows and Linux (full and demo), start the Linux build for 120 frames with and
   without the Steam extension, upload builds and reports;
4. second job (informs): Forward+ on software Vulkan under xvfb at 1280x800, the autoplay
   smoke walk and the sprite bench, screenshots and the bench log uploaded.

Later steps (with the systems): content validation and determinism tests run inside step 2;
the e2e run and golden shots join step 4.

## Steam

`tools\steam_check.cmd` **(exists)** runs the platform adapter against the real Steam client
with app 480 (see steam-integration.md). It is manual, after every change to `SteamBackend`.
