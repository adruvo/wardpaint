# Architecture

Godot 4.7.2 (standard build), GDScript only, statically typed everywhere, Forward+ renderer
on Vulkan. Started from the shared game template (desktop only: the mobile store, lobbies
and the item store are removed). This page is the plan for the whole game; what exists
today is marked **(exists)**, everything else is the design that milestones in
[plan.md](plan.md) build. Game design: [gdd.md](gdd.md).

## Goals of the architecture

1. Game rules are testable without the engine running a level: damage, ammo, wards, AI
   decisions, encounter scripts, saves.
2. Content is data: a new weapon, creature, ward or encounter is a resource file plus art,
   not new code.
3. One level runs at 60 fps on a Steam Deck with headroom (budgets below).
4. A time trial run can be recorded, replayed as a ghost and checked in tests.
5. No god objects: no file over about 400 lines, one job per class.

## Layers

```
src/sim/        Rules. RefCounted only: no Node, no autoload, no Input, no Time, no global
                random. Randomness through SimRng, time through step(dt) at a fixed rate.
  sim/player/     PlayerMotor (velocity from input), PlayerState (health, armour, ammo, limewash)
  sim/combat/     WeaponState (refire, spin-up), DamageModel (falloff, weak points),
                  ProjectileSystem and ProjectileRules (things in flight, splash)
  sim/wards/      WardField (paint, limits, erase, wash, smear), WardEffects (burn, bind,
                  repel on creatures)
  sim/ai/         Brain (state machine), states, Perception, AttackTokens, EncounterDirector
  sim/run/        RunState (level, checkpoint, secrets, timer), TimeTrial, InputRecorder,
                  Campaign (story order, what this build plays, where Continue leads),
                  RunCarry (the kit handed to the next level), Loadout (a level's least kit)
src/data/       Plain data and file formats (exists): GameConfig, SaveStore, SaveMigrations,
                SettingsData. Later: content resources (WeaponDef, CreatureDef, WardDef,
                LevelDef, EncounterDef) and their loaders and validators.
src/core/       Engine helpers without game rules (exists): ObjectPool, Juice, ScreenShake,
                HitStop, InputGlyphs, NodeFind, DevTools.
src/platform/   PlatformBackend, NullBackend, SteamBackend, PlatformFactory (exists).
src/store/      Entitlements: full game or demo build (exists).
src/autoload/   Thin singletons that connect layers to the engine (exists).
src/ui/         Theme, menus, settings, widgets, HUD, pause menu, results card (exists).
src/game/       One level from start to results (exists): LevelRunner (scene, pause, death,
                restart, finish), LevelFlow (pickups, doors, zones, checkpoints, secrets,
                exit), LevelViews, FeedbackHub (wards, creatures, pickups) and
                CombatFeedback (weapons, projectiles) wire rules' signals to view, LevelLaunch,
                CampaignFlow (the campaign of this build, records), GhostFigure, RunClock.
src/world/      Adapters from sim to Godot: PlayerBody (CharacterBody3D), physics queries,
                navigation, creature bodies, projectile rendering. No rules.
src/level/      Levels built from JSON layouts (exists): LevelData, LevelBuilder and the
                builders (terrain, log houses, fences, props, forests), the ornament layout,
                level nodes (trigger zones, doors, pickups, lanterns, boards). They only
                report events; LevelFlow and the sim decide.
src/view/       Presentation: view models, creature animation, VFX, ward rendering,
                ornament renderer, audio cues, camera.
content/        Resources: weapons, creatures, wards, levels, encounters.
```

Allowed dependencies: `view`, `level`, `world` and `ui` may use everything. `autoload` may
use `core`, `data`, `platform`, `store`. `sim` uses only `sim` and plain data from `data`.
Nothing outside `src/platform/steam_backend.gd` calls Steam.

## Sim and view in a shooter

A boomer shooter cannot keep everything engine free: collision, line of sight and navigation
need Godot's physics and navigation servers. The split is therefore:

| Lives in `sim/` (pure, unit tested) | Lives in `world/` (thin adapter, tested by integration tests) |
|---|---|
| What the player wants to do this tick: wish velocity from input, acceleration, friction, air control, jump buffer, coyote time, slide timer | Moving the capsule: `CharacterBody3D.move_and_slide`, step up, floor snap; it reports back grounded, floor normal, hit walls |
| Weapon state: refire timers, ammo, spread pattern from `SimRng`, pellet directions | Ray and shape casts for hits, returned as `HitInfo` (collider id, point, normal, distance, material) |
| Damage: falloff by distance, weak point multiplier, armour, stagger thresholds, death | Applying knockback impulses to bodies |
| Wards: placement validity from a surface report, lifetime, charges, which creatures are inside, burn ticks, erase progress | Projecting the ward onto the surface; overlap shapes that report which creature ids touch which ward |
| AI decisions: perception memory, state machine, attack tokens, target choice | Navigation paths (`NavigationServer3D`), steering, avoidance, line-of-sight rays |
| Encounters: waves, spawn conditions, music intensity | Spawning scenes at marker positions from the pool |
| Run: timer, checkpoints, secrets found, results | Triggers in the level that report "entered", "used", "found" |

The sim never calls the engine. The world layer passes in what it measured through a
`WorldQuery` interface (`raycast`, `overlap`, `path_to`, `line_of_sight`), implemented by
`GodotWorldQuery` in the game and by `GridWorldQuery` (a small 3D grid world) in unit tests.
AI and weapon rules stay testable at thousands of ticks per second.

Fixed rate: physics and sim both step at 60 Hz (`physics/common/physics_ticks_per_second`);
rendering is interpolated with Godot's physics interpolation so 90, 120 and 144 Hz displays
look smooth and the Deck at 60 Hz stays exact. Input is sampled into a `TickInput` record
(move vector, look delta, buttons) once per tick. The look delta is also applied to the
camera every rendered frame for zero-latency aiming, and the tick consumes the accumulated
delta.

## Data-driven content

All content is Godot `Resource` files (`.tres`) under `content/`, loaded by id, validated by
tests. Code reads them; code never holds numbers a designer would tune.

`WeaponDef` (one per weapon):

| Field | Example (shotgun) |
|---|---|
| `id`, `slot`, `unlock_level` | `shotgun`, 3, `c1_l1` |
| `fire_kind` | `HITSCAN_PELLETS` (also `HITSCAN`, `PROJECTILE`, `LOB`, `MELEE`) |
| `damage`, `pellets`, `spread_degrees` | 8, 10, 6.0 |
| `falloff_start`, `falloff_end`, `falloff_min` | 8 m, 20 m, 0.5 |
| `refire_seconds`, `spin_up_seconds` | 0.75, 0 |
| `ammo_type`, `ammo_per_shot` | `shells`, 1 |
| `knockback`, `pierce`, `weak_point_multiplier` | 4.0, 0, 1.0 |
| `projectile`, `launch_pitch_degrees` | a `ProjectileDef` (speed, gravity, radius, bounces, splash radius and fall-off, knockback) for the nail crank and the sling |
| `view_model`, `muzzle_flash`, `trail` | glTF path; flash size (0 for none); rifle trail |
| `fire_sound`, `reload_sound`, `reload_sound_delay`, `spin_sound`, `empty_sound` | sound ids |

`CreatureDef`: health, speeds, size class (light, medium, heavy, boss), perception (view
cone, ranges, hearing), a list of `AttackDef` (wind-up, active and recovery times, damage,
range, projectile), movement mode (walk, fly, climb), ward reactions (burn multiplier, bind
multiplier, can be repelled, erases wards, washes wards), weak points, stagger threshold,
drops, sound families, the scene for its body.

`WardDef`: motif id (shared with the ornament system), shape (disc or line strip across the
painter's aim), slot (Shift+1 to 3), size, cost, lifetime, effect (`BURN`, `BIND`, `REPEL`)
and its numbers (bind speed and projectile factor, charges and push speed), glow colour,
live and effect sounds.

`DifficultyDef` (four files, `Difficulty.all()`): damage taken, creature projectile speed,
limewash cost, limewash floor refill, aim assist floor on a pad, first-play warning. A
session applies one with `Session.apply_difficulty` at a new game, on restore and from the
pause menu at any time.

`LevelDef`: id (`c1_l1`), chapter, scene, par time, secret ids, sketch id, checkpoint ids,
music set, unlocks, time trial seed. `EncounterDef`: waves of (creature id, spawn marker,
lowest difficulty it appears on (`from_level`), delay, condition).

Validation tests load every resource and check ranges and references (every sound and scene
exists, every id is unique, every spawn marker named in an encounter exists in the level
scene), so broken content fails CI before anyone plays it.

## Enemy AI

One structure for all creatures, so a new creature is mostly data:

```
CreatureBody (world)  ->  perception input  ->  Brain (sim)  ->  intent  ->  CreatureBody
   NavigationAgent3D       sees player?            state machine     move target,
   rays, overlaps          heard a shot at P?      + AttackTokens     facing, attack id
```

- `Brain` is a small finite state machine of reusable states: `Idle`, `Alert`, `Approach`,
  `Circle` (wolves), `KeepDistance` (striga), `WindUp`, `Attack`, `Recover`, `Stagger`,
  `Burning`, `Bound`, `Repelled`, `Flee`, plus a few creature specials (`EraseWard`,
  `PinPlayer`, `WashWard`, `HookPull`). Each state is a class of about 50 to 120 lines; the
  creature's data lists which states it uses and their parameters. As built: the chase
  state follows the brain kind (`Circle` for pack hunters, `Hover` for flyers,
  `KeepDistance` for skirmishers, `Approach` for walkers); `Leap` (a perch to perch arc,
  intent move `LEAP`, drawn by the body without physics), `EraseWard`, `Pinned` (a nail
  holds the creature) and `Call` (the pack leader's howl) are reusable specials; the
  states only one brain kind adds or replaces (`Hover`, `KeepDistance`, `Leap`,
  `EraseWard`, the mora's and the vodník's) are registered by `BrainSpecials`, which also
  names each kind's chase state. A ranged attack launches its `ProjectileDef` from the
  attack's `launch_offset` through `BrainContext.projectiles` on the low arc (`Ballistics`),
  lists the shot in `BrainContext.launched` and starts the attack's cooldown
  (`Brain.cool_down`); `Pack` holds the leader rules (no flight while he lives, lunges in
  pairs, call back).
- The navigation mesh is baked at load from the static colliders (`LevelWorld`). Doorways
  are narrower than the mesh keeps open, so every house doorway and fence gate carries a
  `NavigationLink3D` (`LevelBuilder`); a doorway with a door is enabled only while its door
  stands open, so creatures follow the player into a house exactly when they could walk in.
- `Perception` keeps a memory of the last seen and heard player position with decay. Sight
  needs a view cone and a ray; rays are budgeted (at most 24 line-of-sight rays per tick for
  all creatures together, round robin).
- `AttackTokens` (sim, per arena): at most 3 creatures attack at once (gdd.md). Tokens go by
  distance and by how long a creature has waited. Fights stay fair without dumb creatures.
- Decisions run at 20 Hz, staggered across creatures (each creature thinks every third
  tick); movement and animation run every tick.
- Wards are terrain to the AI: a walker's path that runs over a live floor ward is bent
  through a waypoint beside it or through another open doorway or gate when that way is at
  most 1.5 times as long (`WardDetour`, in each `Brain`, using `WorldQuery.path` and
  `WorldQuery.passages`: the navigation map and its enabled doorway links in the game, a grid
  search in tests). Rechecked twice a second per creature or when the goal moves. Godot's
  navigation has no per-area cost that can be laid over the baked mesh at run time, so the
  cost is decided in the sim instead; states react when a creature is inside a ward.
- Bosses use the same Brain with phase lists in their data; a phase change is an event the
  view turns into a set piece.
- `EncounterDirector` (sim) runs the `EncounterDef` of an arena: waves, spawn conditions,
  and an intensity value from 0 to 1 that the music layers follow.

## Projectiles

Creature and player projectiles are not nodes. `ProjectileSystem` (sim) keeps a list of
`Projectile` records (position, velocity, thrower, def, bounces left) stepped at 60 Hz:
gravity, a segment test against creature and player columns (`column_hit`) and one
`WorldQuery.ray` against the static world per projectile per tick. It returns
`ProjectileEvent`s (bounce, burst, hit creature, hit world, hit player, expired);
`ProjectileRules` turns a player shot's event into damage (weak points for nails, splash
with fall-off and knockback, stopped by walls, for salt pots). Creature shots are scaled by
the difficulty and slowed inside a knot; a homing shot (the spark) turns toward the
player at its turn rate, and a shot with a patch (the curse bolt) leaves a `SlowPatches`
entry where it lands. The view (`ProjectileView`) draws nails as short
emissive streaks and salt pots as the tumbling glTF pot, each starting at the view model's
muzzle and converging onto the true path within 0.1 s. Budget: 200 live projectiles, the
oldest is dropped beyond.

## Save, checkpoints and versioning

Two files in `user://`. Only `save.json` is synced by Steam Auto-Cloud (configured in
Steamworks, no code); settings stay per machine, because a Deck and a desktop need different
graphics and controls.

- `settings.cfg` **(exists)**: `SettingsData`, written when a settings screen closes.
- `save.json` **(exists)**: `SaveStore` with atomic write, backup, recovery of corrupt files
  and of files from a newer build, and `SaveMigrations`.

Save format version 3 **(exists)**. The template's history was reset to one version before
any release; v2 added `lowest_difficulty` to the run, v3 the run counts the achievements
ask about (`wards_painted`, `weapons_used`, `burned`, `attacks_taken` in `level_state`):

```
{
  "version": 3,
  "levels": {
    "c1_l1": {"finished": true, "best_time_ms": 412300, "secrets": ["c1_l1_s1"],
              "sketch": true, "best_difficulty": 2, "par_beaten": false}
  },
  "run": {}
}
```

`run` is the campaign in progress (empty when none). The checkpoint milestone fills it:

```
"run": {"level": "c1_l2", "checkpoint": "c1_l2_cp1", "difficulty": 1,
        "player": {"health": 87, "armour": 25, "limewash": 60, "weapons": ["axe", "shotgun"],
                   "ammo": {"shells": 18}, "wards": ["sun"]},
        "level_state": {"dead_spawns": [], "taken_items": [], "opened_doors": [],
                        "found_secrets": [], "wards_painted": 2,
                        "weapons_used": ["axe", "shotgun"], "burned": 4,
                        "attacks_taken": {"wolf_lunge": 3}},
        "elapsed_ms": 734000}
```

Decisions:

- **Checkpoints, no quicksave** for 1.0. A checkpoint stores ids of what changed (spawns
  killed, items taken, doors opened), not the whole world; restoring loads the level scene
  and removes or opens those. Live creatures and wards are not saved: a checkpoint is taken
  only when the arena is calm (no creature in an alert state). The save stays small, survives
  level edits (unknown ids are ignored and logged) and is cheap to test.
- Every level start and one or two calm points per level are checkpoints. Death restarts at
  the last one in under 3 s.
- Format change: bump `CURRENT_VERSION`, add one step, one fixture, one test; old steps are
  never edited **(exists, enforced by `test_every_version_has_a_fixture`)**.
- Level ids are stable forever; a renamed level keeps its id.
- The demo writes the same format, so a demo save continues in the full game.

### Campaign progression (exists, milestone 3)

- `Campaign` (sim) holds the chapters (`content/chapters`), the level ids whose layout file
  exists in this build (`CampaignFlow.built`: a level another milestone has not made yet is
  simply not there) and, in a demo build, the `DemoDef` (`content/demo/demo.tres`: levels 1
  and 2, the time trial of level 1). `following` is the story order across chapters;
  `after` says where Continue on a campaign results card leads: `NEXT_LEVEL`, `DEMO_END`
  (the demo's last level) or `MENU` (the story ends, or the next level is not built).
- At the level end `LevelRunner._finish` writes the run of the next level into the save:
  `RunCarry.next_run` keeps weapons, wards, ammunition, limewash, armour and any overheal,
  raises health to at least 100, drops the keys, keeps the difficulty, and puts the
  checkpoint at `start` with an empty `level_state`. Quitting on the results card or in the
  demo end card therefore continues at the next level. The format is the one above, so the
  save version stays 3.
- A level begins at `start` (new run, carried run, time trial, death before the first
  checkpoint) by `Loadout.apply` of its layout's `loadout`: every weapon and ward of it, and
  the more of each amount. Played on its own a level gets exactly its loadout; a carried run
  is never lowered by it.
- Continue on the results card launches the next level in `CONTINUE` mode through
  `LevelRunner.change_scene` (`SceneRouter.go_to`; tests put a recorder there), shows the
  `DemoEndCard`, or goes to the menu. A time trial always goes to the menu and never touches
  the run.

## Determinism and replays

Deterministic: the sim, given the same `TickInput` stream, the same seed and the same
`WorldQuery` answers. Not deterministic: Godot's physics across machines and builds
(floating point in the solver). Full re-simulation replays are therefore not promised across
machines, and the design does not depend on them:

- **Ghosts** for time trials are a recorded pose stream (position, yaw, pitch, weapon,
  action flags) at 20 Hz, delta-compressed, about 25 KB per 5 minutes. They play back
  exactly on any machine because nothing is simulated.
- **Input recordings** (`InputRecorder` **(exists)**) store the `TickInput` stream (29
  bytes a tick, zstd) plus a state hash (`SessionHash`: SHA-256 of the rng state, clock,
  player, weapon, wards, projectiles and creatures with their brain states, rounded to
  centimetres) every 60 ticks. On the same build and machine a replay re-simulates the run
  and must match every hash; `replay()` returns the first tick that differs. The
  determinism test in CI steps the rules without physics (`test/fixtures/replay_world.gd`,
  `GridWorldQuery`), plays each scripted run twice and replays the committed recordings in
  `test/fixtures/replays/`. A deliberate rule change re-records them with
  `tools\record_replays.cmd`. Risk noted: the committed hashes come from Windows x86-64;
  if the Linux CI runner ever rounds a float differently the test names the tick. The
  player's bug report button ("send the replay file") is later work.
- **Ghost format 2** **(exists)** adds the pitch and per-sample action flags (fired,
  painted) so the ghost figure aims its brush and flashes when the run fired. Format 1 files
  still load.
- **Par** is the rule from Doom: our own fastest run (`trial_fastest_seconds` in the level
  JSON) rounded to 10 s plus 30 s (`TimeTrialRules.par_ms`). The HUD shows it under the
  clock; the clock turns to the danger colour past it.
- All sim randomness comes from `SimRng` **(exists)** with the level's seed (time trial) or a
  seed stored in the run (campaign). View-only randomness (snow, sparks) uses its own
  generator and never feeds back into the sim.
- Leaderboard entries carry the build number (1.2.3 is 10203) and difficulty in the details
  field; a time under a third of par is not sent and is logged (`TrialBoard.submit`). No
  server-side validation (a single player game without an own server).

## Platform layer (exists)

```
game code  ->  Platform.backend (PlatformBackend)  ->  NullBackend   (local JSON, tests, no Steam)
                                                   \->  SteamBackend  (GodotSteam via Object.call)
           ->  Platform.entitlements (Entitlements: full game or demo build)
```

| Feature | Use in Wardpaint |
|---|---|
| Achievements, stats | `AchievementService.settle`: `add_stat_int` for the run's `StatTally`, then `unlock_achievement` for every `AchievementDef` whose rule holds (`AchievementRules`), then `store_stats`; at checkpoints, level end and when leaving a level. Offline the unlock shows as a toast |
| Leaderboards | one board per level, `time_<level id>`, declared ascending with `define_board` so Steam finds or creates it ascending (`findOrCreateLeaderboard`) and a board made by hand the other way is logged (`misordered_boards`); `submit_score(board, ms, details)` with details [build, difficulty]; the results card shows rank and the rows around the player (`TrialBoard`) |
| Rich presence | `RichPresence`: `steam_display` token `#Menu`, `#Campaign` ("Chapter 1 - The Last Lantern"), `#TimeTrial`, `#Level`, with `chapter` and `level` params; `status` carries the line in the game's language. Token files `ci/steam/rich_presence_<language>.vdf` are generated from `locale/strings.csv` |
| Cloud | Steam Auto-Cloud of `save.json` (settings stay per machine) |
| Store page | `open_store_page()` from the demo's end card |
| Steam Input | the game reads Godot joypad input; Steam Input provides the Deck and gyro layer |

`NullBackend` boards sort descending unless declared ascending (`define_board`), with
`is_better` deciding which score a keep-best upload keeps. Platform code is tested against `NullBackend` and `FakeSteam`, which mirrors the GodotSteam
4.24 signatures. Details: [steam-integration.md](steam-integration.md).

## Rendering and levels

- Forward+ on Vulkan **(exists in project.godot)**, physics interpolation on, MSAA off, FXAA
  or SMAA as options, FSR 2 upscaling for weak GPUs.
- Levels are built at load time by GDScript builders from a JSON layout per level
  (content/levels/README.md) **(exists)**: a height grid terrain, log houses made log by
  log, fences, props and fir forests as MultiMesh. Each house gets a painter's style
  (OrnamentStyle, from its seed) and its own ornament layout per wall and gable
  (OrnamentLayout) written into a small placement texture, sorted by left edge so the log
  wall shader stops early, that the shader reads together with the global SDF atlas of
  motifs, so no two houses look the same. The main menu builds its own composed backdrop
  from content/menu/backdrop.json with the same builders, so level edits never break the
  menu shot. Wards are
  drawn by the same shaders through the global `ward_data` texture (`WardRenderer`): one
  row per ward, six RGBA float columns: centre and size; normal and motif; along axis and
  strength; side axis; glow colour and strip width (0 for a disc); erase, wash, smear and
  pulse amounts that `ornament.gdshaderinc` turns into a grey hatch, running streaks or
  claw smears over the paint. Creatures and view
  models are glTF files built by Blender scripts (art/blender).
- Occlusion: rooms and yards are separated by occluders (`OccluderInstance3D`) and doors;
  visibility ranges (HLOD) for distant houses on the mountain levels.
- Lights: one directional moon with 2 to 4 shadow cascades (by preset); lanterns are omni
  lights of which only the nearest few cast shadows (distance fade); fire flicker is done in
  the view layer only.

## Performance budgets

Target: **Steam Deck, 1280x800, "Deck" preset, 60 fps**, measured in the busiest arena of
each level by the level bench (testing.md) and on the device. Valve requires only 30 fps at
800p for Verified [S1]; 60 is our bar because the genre is about speed.

| Budget | Steam Deck (Deck preset) | Desktop reference (GTX 1060 class, High, 1080p) |
|---|---|---|
| Frame time | p95 under 16.6 ms, worst under 25 ms in a 60 s run | p95 under 8.3 ms |
| Main thread CPU | under 8 ms: sim and AI 2 ms, physics 2 ms, scene and scripts 2 ms, render submit 2 ms | under 5 ms |
| GPU | under 14 ms | under 7 ms |
| Draw calls (after instancing) | under 1,500 | under 3,000 |
| Shadowed lights in view | moon (2 cascades, 2048) + 3 omni (1024) | moon (4 cascades, 4096) + 8 omni |
| Unshadowed lights in view | under 32 | under 64 |
| Visible triangles | under 1.5 M | under 4 M |
| Live creatures | 24 typical, 30 hard cap | same |
| Live projectiles | 200 | same |
| Particles | 4,000 | 10,000 |
| SSAO / SSIL / SDFGI / volumetric fog | SSAO half resolution, no SSIL, no SDFGI, fog low | all on except SDFGI |
| RAM | under 2.5 GB | under 3 GB |
| VRAM | under 1.5 GB | under 3 GB |
| Level load | under 8 s | under 4 s |
| Checkpoint restart | under 3 s | under 1.5 s |
| Time trial restart | under 0.5 s (no reload) | same |
| Shader hitches | none over 33 ms after the first load (pipelines warmed during load) | same |

The Deck's GPU is 8 RDNA 2 compute units at up to 1.6 GHz with a 4 to 15 W APU [S5].
From the Godot docs: real-time lights and shadows are the most expensive part; share
materials and meshes for automatic instancing, use `MultiMesh` for many objects, and test
fill rate by shrinking the window [S2][S3]. No measured Godot Forward+ numbers for the Deck
were found, so milestone 1 measures them on the device before levels are built.

Quality presets: Low, Deck, Medium, High, Ultra, plus custom. The Deck preset is chosen on
first start on a Steam Deck (the `SteamDeck` environment variable is 1).

## Autoloads (exists)

| Name | Job |
|---|---|
| `Events` | Signal bus only: setting changed, toast, input device changed |
| `Settings` | Loads `user://settings.cfg` into `SettingsData`, applies it |
| `Platform` | Owns `backend` and `entitlements`, pumps Steam callbacks |
| `Save` | Holds the save dictionary; files through `SaveStore` |
| `Audio` | Pooled SFX and UI players, music, automatic button sounds |
| `InputHints` | Tracks the last used device for glyphs |
| `SceneRouter` | Scene changes with a fade, toasts, dev tool hook |

None of them contain rules, and the game adds no autoload for rules: the level scene owns
the sim objects of the run.

## UI (exists, restyled in milestone 1)

Base size 1920x1080, `canvas_items` stretch with `expand`, so 1280x800 and ultrawide get more
room instead of bars. The smallest theme font is 24 px (16 px on a Deck screen; Valve's limit
is 9 px [S1]). Every screen works with keyboard, pad and mouse; focus is visible; modals go
through `UiOverlay`. Texts are keys in `locale/strings.csv` with English and Slovak filled.
The theme is built in code from `Palette` by `ThemeBuilder`.

The main menu **(exists)**: Continue (only when this build can play the saved run's level),
New game (difficulty picker, then level 1), Chapters (once a level was finished), Settings,
Quit. The `ChapterScreen` lists the playable levels of a chapter with best time, secrets of
three and the par stamp; a finished level, the first one and the one after a finished level
can be started (it asks before replacing a saved run, then the difficulty), a finished
level's time trial too (in the demo only the demo's own). Up and down walk the levels,
left and right go to the time trial, LB/RB or Q/E switch chapters when more have levels.

Settings **(exists, milestone 2)**: the screen has six tabs (picture and sound,
accessibility, HUD and crosshair, camera, aim, bindings) switched with LB/RB, Q/E or Page
Up/Down and by mouse (`SettingsScreen`, `SettingsPages`, `SettingsRows`,
`SettingsBindings`). The milestone 2 options live in one table, `SettingsSchema` (section,
limits; type from the default), so read, write, reset and clamping are one loop. Applied at
once: `FlashLimit` (muzzle, burst and ward lights capped, flash sprites dimmed),
`TextScale` (every theme font size from its built size), HUD scale/opacity/minimal/outline
(`Hud._apply_options`), captions (`Captions`: size, band, direction), dead zones and split
sensitivity (`InputSampler.shape_stick`). The colour-safe palette is one lookup:
`Palette.role` for HUD and damage arcs, `Palette.glow` for content glow colours (ward glow
and light, projectile glints) so folk red becomes #E08A1E and wisp green #4CC9F0 wherever
they are drawn.

## Dev tools (exists)

`DevTools` reads arguments after `--`: `--autoplay=smoke` (scripted playtest with
screenshots) and `--bench=N` (bench). Tools, tests, docs and gdUnit4 are excluded from
exports.

## Sources

- [S1] Steam Deck compatibility review: https://partner.steamgames.com/doc/steamdeck/compat
- [S2] Godot docs, optimizing 3D performance: https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html
- [S3] Godot docs, GPU optimization: https://docs.godotengine.org/en/stable/tutorials/performance/gpu_optimization.html
- [S4] Godot docs, renderers (Forward+ features): https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- [S5] Steam Deck hardware: https://www.steamdeck.com/en/tech/deck
