# Level layouts

A level is one JSON file in this folder. `LevelBuilder` (src/level/level_builder.gd) turns it
into a `LevelWorld` at load time: there is no hand-made scene per level. Preview any layout
without playing it:

```
tools\level_preview.cmd res://content/levels/last_lantern.json [quality]
```

It writes stills of fixed views to `out/level/<id>/`. All positions are metres; a point is
`[x, z]` on the ground (height comes from the terrain) or `[x, y, z]`. Yaw is degrees,
0 looks to -Z.

| Field | What it holds |
|---|---|
| `id`, `name_key` | Level id (saves, records, ghosts) and its translated name |
| `par_seconds` | Time trial par (gdd "Time trial"): our fastest run rounded up, plus 30 s |
| `terrain` | `origin`, `size`, `seed`, `edge`, `edge_width`, `flats`, `paths`, `stream` (see `Terrain`) |
| `light` | `moon_pitch`, `moon_yaw`, `moon_energy`, `ambient`, `fog`, `volumetric_fog`, `exposure` |
| `houses` | `id`, `at`, `size` [w, d], `yaw`, `rows` of logs, `seed` and `density` (0 sparse, 1 medium, 2 full) of the ornament layout, `floor`, `lit` windows, `door` {`wall`, `offset`, `width`, optional `leaf` and `key`}, `windows` |
| `fences` | `id`, `height` (1.0 can be jumped, 1.7 cannot), `points` |
| `forests` | Fir belts: `from`, `to` (corners of the area), `count`, `seed` |
| `props` | `id`, `kind` (woodpile, stump, well, cross, haystack, beehive, barrel, bench, bridge, shelter, threshold), `at`, `y`, `yaw`, `length` (bridge) |
| `lanterns` | `id`, `at`, `height`, `kind` (post or hang), `energy`, `range`, `swing`, `shadow`, `lit` |
| `boards` | Boards the axe breaks: `id`, `at`, `yaw`, `size` |
| `pickups` | `id` (unique in the level), `pickup` (content/pickups id), `at`, `y`; optional `prompt` + `action` and `start` (an encounter) |
| `zones` | Trigger boxes: `id`, `at`, `y`, `size`; conditions `requires_ward`, `requires_weapon`, `requires_item`, `requires_encounter` (ignored in a time trial); actions `start`, `prompt` + `action`, `keeper_ward`, `checkpoint`, `secret`, `exit` |
| `spawns` | Player spawns: `start` and one per checkpoint id |
| `markers` | Named points the encounters spawn creatures at |
| `encounters` | `id`, `waves` [{`after_left`, `delay`, `spawns` [{`creature`, `marker`, `pack`, `delay`}]}] |
| `bot_route` | The bot's waypoints (docs/testing.md): `to`, `straight`, `jump_at`, `look`, `use`, `ward_at`, `wait` (an encounter), `resume` (a checkpoint id the route continues from) |

`test/unit/level_data_test.gd` checks that everything a layout names exists: pickups,
creatures, markers, encounters, input actions of prompts and their texts in both languages.

Par of "The Last Lantern" (75 s) comes from the bot's time trial run (41.6 s, rounded up to
45 s, plus 30 s), because no person has recorded a run yet. Replace it with the owner's
fastest run.
