# Plan to 1.0

Milestones in order. A milestone is done only when every point of its definition of done is
true, checked by tests, by screenshots that a person looked at, and by playing. The owner's
plan starts Wardpaint's production after the vertical slice of the other game; milestone 0
was done before that, on 2026-12-22.

Rules for every milestone (from the owner's brief): no TODO, stubs, placeholder assets or
disabled tests; a feature is done only when implemented fully, tested, visually finished
(animation, sound, feedback), documented and played. Anything that cannot be finished whole
in its milestone is not started. Lint, tests and CI green before anything is merged.

## Milestone 0: design and skeleton (done 2026-12-22)

- [x] Market research and decision ([research.md](research.md), [decision.md](decision.md))
- [x] [gdd.md](gdd.md), [architecture.md](architecture.md), [art-bible.md](art-bible.md),
  this plan, [testing.md](testing.md)
- [x] Project from the template: Steam only, Forward+, mobile store, lobbies, item store and
  the placeholder game removed; save format reset to version 1
- [x] Lint and tests green; GitHub Actions workflow for lint, tests, coverage, Windows and
  Linux export and a visual smoke run

## Milestone 1: vertical slice (feel first) (done 2026-12-23 except the owner gates)

Goal: one level, "The Last Lantern", in final quality: the axe, the shotgun, the sun ward,
the bubák and the wolf, tuned until the shotgun and the movement hold up next to DUSK and
CULTIC. Nothing else is built before this holds up.

Order inside the milestone:

1. Feel room: a graybox yard, the player motor, the shotgun and one bubák. Tuned side by side
   with DUSK and CULTIC (same mouse, same sensitivity in cm/360, recorded clips compared
   frame by frame for: time to top speed, jump arc, shot to impact feedback delay, kill
   readability). Owner plays it. Only then step 2.
2. Sun ward and the wolf pack in the feel room; the ward reads in one second to a new player.
3. Steam Deck measurement: the feel room with 24 creatures on a real Deck at the Deck preset;
   budgets in architecture.md confirmed or changed in writing.
4. Ornament system: motif data, SDF atlas tool, layout grammar, wall shader, ward projector.
5. Level 1 built and lit to the art bible; creatures modelled, rigged and animated; all sounds;
   music layers.
6. HUD, pause menu, results card, play entry in the main menu, new menu look (palette,
   fonts, painted panels), first checkpoint and save of level records.

Definition of done (status 2026-12-23, built by an agent; the three points that need people
are not faked, they are the owner gates below, and the pad point waits for the same people):

- [x] Level 1 playable from the main menu to the results card and back, with one mid-level
  checkpoint; death and restart under 3 s (e2e run: restart 1.4 s of game time).
- [x] Movement numbers of gdd.md implemented in `PlayerMotor` with unit tests; tuned values
  written back into gdd.md ("Feel numbers and how they were tuned": measured against
  published DUSK and CULTIC numbers and frame-by-frame study of their footage, not by a
  person playing side by side).
- [x] Axe, shotgun and sun ward complete: data, view models, animations, sounds, VFX, unit
  tests of their rules.
- [x] Bubák and wolf complete: models, rigs, every clip in the art bible list, sounds, AI with
  unit tests of their brains and an integration test in the level.
- [x] Ornament system renders every house of level 1 differently; wards use it.
- [x] Settings: FOV, head bob, camera shake, sensitivity (cm/360 shown), invert, aim assist
  strength, crosshair, subtitles and captions, rebinding of all new actions on keyboard,
  mouse and pad; tests for each.
- [ ] Pad aiming with friction and magnetism as specified; tested by sim unit tests
  (done) and played (not done: no pad was played by a person).
- [x] Bot playthrough finishes level 1 on Shepherd; time trial of level 1 with ghost.
- [ ] Deck: 60 fps p95 in the busiest arena at the Deck preset, measured on the device
  (owner gate; measured only on the development PC at the Deck preset and 1280x800, see
  testing.md); all text at least 16 px at 1280x800 (done, theme test and screenshots);
  plays fully with the Deck controls (every action has a pad binding, tested; not played on
  a Deck).
- [x] Screenshots at 1920x1080 and 1280x800 reviewed with the checklist in art-bible.md,
  compared side by side with CULTIC and DUSK; the weakest screen named and fixed (the hands
  were drawn turned upside down by the view model shader; the start inside the dark shed
  faced a lantern that burned out the picture).
- [x] English and Slovak texts; no placeholder asset anywhere (checked by the asset test,
  test/unit/asset_test.gd).
- [ ] At least 5 outside playtests of the slice; first-minute notes acted on (owner gate).

Level 1 is built to its full planned layout (gdd.md "Level 1, The Last Lantern, as
built"): ten spaces, three key and lock pairs, five checkpoints, three secrets, 159 creatures
on Shepherd. The bot finishes it in 356 to 563 s depending on the seed and deaths (bot time x 1.6 is
9.5 to 15 minutes, before the secrets a player hunts for; the plan is 12 minutes since 2026-12-23,
see gdd.md "Level 1, The Last Lantern, as built" for why; real playtests decide). Difficulty selection and its
factors (the sim has them, nothing sets them yet) are milestone 2.

### Owner gates before release

These need people or hardware the building agent does not have. They are not optional and
are not replaced by the measurements above; each must be done before the slice is called
finished for release:

1. The owner plays the feel room and level 1 side by side with DUSK and CULTIC (same mouse,
   same cm/360) and accepts or changes the feel numbers in gdd.md.
2. The level bench (`tools\level_bench.cmd`) runs on a real Steam Deck at the Deck preset;
   p95 frame time recorded in testing.md and the budgets in architecture.md confirmed or
   changed. The game is played on the Deck with its controls.
3. At least 5 outside playtests of the slice, first-minute notes written down and acted on.

## Milestone 2: all mechanics

Goal: every system of 1.0 exists in final quality in a test arena, so the remaining
milestones are only content.

- [x] Revolver, nail crank, salt pots, bear rifle: data, art, sound, tests (milestone 2a;
  shown in the proving yard, content/levels/arena.json, `tools\autoplay.cmd 1920x1080 arena`).
- [x] Knot and star wards; ward counters (erase, wash, smear) as rules, looks and sounds,
  shown in the proving yard through the ward field (the creatures that use them come with
  the next item). Ward rule 4 built in milestone 2b: walkers path round live floor
  wards (`WardDetour`); the pad weapon wheel (Y held) with slow time on the easy levels.
- [x] Bludička, striga, mora, vodník, alpha wolf: art, sound, AI, tests (gdd.md
  "Bludička, striga and alpha wolf, as built" and "Mora and vodník, as built"; all in the
  proving yard after the wolf pack).
- [x] Difficulty levels with spawn masks; changeable at any time; tests (level 1 masked;
  bot runs on all four levels in testing.md).
- [x] Time trial: par, ghost, input recordings with determinism test, Steam leaderboards
  (ascending sort added to `NullBackend` with tests), plausibility check (milestone 2b;
  boards found or created ascending, rank and neighbours on the results card).
- [x] Achievements and stats wired; rich presence (30 achievements in data, 8 reachable in
  the current build, the rest wait for their levels; list in release.md).
- [x] Full settings and accessibility list of gdd.md; colour-safe palette; captions
  (settings screen in six tabs, shots at 1920x1080 and 1280x800 from `tools\autoplay.cmd`).
- [ ] Performance: the "all creatures" arena within the Deck budgets. The bench exists
  (`tools\creature_bench.cmd`, testing.md); a reading on a quiet machine and on a Deck is
  still to be taken.

## Milestone 3: chapter 1 and the demo

- [ ] Levels 1 to 3 and the Belfry boss, final quality, each with 3 secrets and a sketch.
- [ ] Demo build (levels 1 and 2, time trial of level 1), demo save carries over.
- [ ] Steam store page assets made from the game: capsule, 5 screenshots, a 60 s trailer.
- [ ] Bot playthroughs of chapter 1 on all difficulties; real playtests (10 players): demo
  median playtime at least 25 minutes and at least 60 % finishing level 1 (decision.md kill
  criteria use 15 minutes and 40 %; this is our own higher bar).
- [ ] Ready for a Steam Next Fest (the date is the owner's decision).

## Milestone 4: chapter 2

- [ ] Levels 4 to 7 and the Mill Pond boss, final quality, secrets and sketches.
- [ ] Bot playthroughs and playtests; length measured against gdd.md.

## Milestone 5: chapter 3 and the ending

- [ ] Levels 8 to 10 and Morena, final quality, secrets and sketches.
- [ ] The ending (the first morning), credits, extras page with sketches.

## Milestone 6: release candidate

- [ ] Whole campaign played start to end on every difficulty by people; bots on every level.
- [ ] Steam Deck: every point of the Verified checklist checked on a device; submitted for
  review.
- [ ] Performance budgets met on every level (bench numbers recorded in testing.md).
- [ ] Localisation complete (English, Slovak), text overflow checked by screenshots.
- [ ] Save migration from every demo build tested by fixtures.
- [ ] Crash and error log review: no error in the log of a full playthrough.
- [ ] Store page final, trailer final, price 14.99 USD set with regional prices.

## Milestone 7: launch 1.0

- [ ] Release build from CI, uploaded with the Steam build scripts in `ci/steam/`.
- [ ] Launch day watch: crash reports, reviews, Deck reports; a patch process ready.

## Not planned

Everything listed under "Not in 1.0" in gdd.md. Ideas that come up during production go to
a list in this file below this line and are only taken up after 1.0.
