# Level layouts

A level is one JSON file in this folder. `LevelBuilder` (src/level/level_builder.gd) turns it
into a `LevelWorld` at load time: there is no hand-made scene per level. Preview any layout
without playing it:

```
tools\level_preview.cmd res://content/levels/last_lantern.json [quality] [view,view]
```

It writes stills of the layout's `views` (or only the named ones) to `out/level/<id>/`. A map from above (houses,
fences, paths, lanterns, pickups, zones, spawn markers and the bot route) comes from
`python tools/level_map.py content/levels/last_lantern.json`. All positions are metres; a point is
`[x, z]` on the ground (height comes from the terrain) or `[x, y, z]`. Yaw is degrees,
0 looks to -Z.

**The JSON file is the source of truth and is edited by hand.** No script generates it and
nothing in the build rewrites it, so a level is reproduced from the repository alone. (The
first full layout of "The Last Lantern" was typed out with the help of a one-off script that
was thrown away on purpose: the file has been tuned by hand since, and keeping the script
would leave two sources that disagree.) Two checks keep hand edits safe:

- `python tools/level_format.py content/levels/last_lantern.json` puts the file back in its
  editing format (one entry per line in every list, terrain and markers one field per line);
  `tools\lint.cmd` and CI fail when a file is not in that format.
- The tests load every layout: names that must exist (`test/unit/level_data_test.gd`), every
  house standing on level ground, so a moved house needs its `flats` entry moved with it
  (`test/unit/level_parts_test.gd`); `tools\bot.cmd` then plays the level to its end.

A house needs a flat at its `at` with a radius of at least half its longer side plus 1 m; on
a hill the flat's `height` is the hill's height there.

| Field | What it holds |
|---|---|
| `id`, `name_key` | Level id (saves, records, ghosts) and its translated name |
| `trial_fastest_seconds` | Our own fastest time trial run; par is that rounded to 10 s plus 30 s (gdd "Time trial", `TimeTrialRules.par_ms`). Left out: no par |
| `loadout` | Optional: the least kit the level starts with, `{"weapons": [...], "wards": [...], "ammo": {"shells": 24}, "limewash": 60, "health": 100, "armour": 25}` (every field optional). Played without a carried run (chapter screen from this level, time trial, bot, tests) the painter starts with exactly this; arriving from the level before (results card Continue) the carried kit keeps the more of each (`Loadout.apply`). It should hold what the levels before hand out, so a level started on its own is fair. Level 1 has none |
| `terrain` | `origin`, `size`, `seed`, `edge`, `edge_width`, `hills` [{`at`, `radius`, `height`}], `drifts` (snow against walls: {`from`, `to`, `width`, `height`}), `flats`, `paths`, `streams` [{`points`, `width`, `depth`, `ice`}] (see `Terrain`) |
| `light` | `moon_pitch`, `moon_yaw`, `moon_energy`, `ambient`, `fog`, `volumetric_fog`, `exposure` |
| `houses` | `id`, `at`, `size` [w, d], `yaw`, `rows` of logs, `seed` and `density` (0 sparse, 1 medium, 2 full) of the ornament layout, `floor`, `lit` windows, `door` {`wall`, `offset`, `width`, optional `leaf` and `key`}, `windows` |
| `fences` | `id`, `height` (1.0 can be jumped, 1.7 cannot), `points` |
| `forests` | Fir belts: `from`, `to` (corners of the area), `count`, `seed` |
| `props` | `id`, `kind`, `at`, `y`, `yaw`, `seed`; yard kinds (VillageProps): woodpile, stump, well, cross (graves and gate posts), beehive, barrel, bench, bridge (`length`), shelter, threshold; open snow kinds (FieldProps): haystack, logs (felled trunks on chocks, `length`), branches (fallen fir boughs, `count`, no collision), chips (round a chopping block, no collision), signpost (crossroads post with a shrine board and arrow boards towards `arrows`, yaws in degrees); farm kinds (FarmProps): tree (`height`), sledge, trough, mill_wheel (`radius`, turns), millstone, effigy; interior kinds (InteriorProps): workbench, shelf, table, bed, sack, bucket, crate, stove, tools, ladder (`height`), straw_heap, planks (`size` [w, d], a floor with skirting) |
| `lights` | Light pools without a lantern: `id`, `kind` (`glow` omni or `shaft` spot), `at`, `height`, `range`, `energy`, `color`, `fog`; a shaft also `pitch`, `yaw`, `angle` |
| `trails` | Footprints in the snow: `id`, `kind` (`boots`, `wolf`, `drag` for a bubák, `sledge` for the runners of a hauled sledge), `points`, `seed` |
| `gates` | Plank gates in fence lines, opened with use: `id` (a door id), `at`, `yaw`, `width`, `height`, `key` |
| `lanterns` | `id`, `at`, `height`, `kind` (post or hang), `energy`, `range`, `swing`, `shadow`, `lit` |
| `boards` | Boards the axe breaks: `id`, `at`, `yaw`, `size` |
| `pickups` | `id` (unique in the level), `pickup` (content/pickups id), `at`, `y`; optional `prompt` + `action` and `start` (an encounter) |
| `zones` | Trigger boxes: `id`, `at`, `y`, `size`; conditions `requires_ward`, `requires_weapon`, `requires_item`, `requires_encounter` (ignored in a time trial); actions `start`, `prompt` + `action`, `keeper_ward`, `checkpoint`, `secret`, `exit` |
| `spawns` | Player spawns: `start` and one per checkpoint id |
| `markers` | Named points the encounters spawn creatures at |
| `perches` | Points a striga leaps to and clings on (roof ridges, wall tops, woodpiles): `[x, y, z]` with `y` metres above the snow |
| `encounters` | `id`, `waves` [{`after_left`, `delay`, `spawns` [{`creature`, `marker`, `pack`, `delay`, `alerted`, `from`}]}]. `from` is the easiest difficulty the spawn appears on (`shepherd`, `night_watch`, `hollow_night`; missing means every level): Pilgrim meets fewer creatures, the two hard levels more (docs/gdd.md "Difficulty") |
| `views` | Viewpoints for `tools\level_preview.cmd`: `id`, `at` [x, y, z] (y above the snow), `look` |
| `bot_route` | The bot's waypoints (docs/testing.md): `to`, `straight`, `jump_at`, `look`, `use`, `ward_at`, `ward_slot` (the ward shape to paint with), `weapon` (the weapon the bot prefers from here on), `wait` (an encounter; a step with `wait` does not walk, put the walk in the step before), `resume` (a checkpoint id the route continues from) |

`test/unit/level_data_test.gd` checks that everything a layout names exists: pickups,
creatures, markers, encounters, input actions of prompts and their texts in both languages.

Par of "The Last Lantern" (75 s) comes from the bot's time trial run (41.6 s, rounded up to
45 s, plus 30 s), because no person has recorded a run yet. Replace it with the owner's
fastest run.
