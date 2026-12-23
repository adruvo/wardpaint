# Wardpaint - game design document

Status: design for 1.0, written 2026-12-22 before any gameplay code. Why this game and the
market data: [decision.md](decision.md), [research.md](research.md). How it is built:
[architecture.md](architecture.md). How it looks and sounds: [art-bible.md](art-bible.md).
Order of work: [plan.md](plan.md). Sources are numbered [S1] and listed at the end.

## One sentence

A fast single-player folk-horror shooter: on the longest night of winter the creatures of
old stories come down into a snowed-in mountain village, and the village painter fights them
with a shotgun and with white limewash ornaments that burn, bind and repel what crosses them.

## Premise

The village has always painted its dark log houses with white ornaments. Everyone says it is
to keep the wood from cracking. The painter knows the other reason. On the night of Lucia,
the peak of the "witches' days" between Catherine's Day and Lucia [S20], the old patterns
fail, the lanterns go out one by one and the night walks in. The player is the painter: a
valaška axe, a bucket of limewash, a brush, and a dead hunter's shotgun.

No dialogue scenes, no cutscenes longer than a few seconds, no text walls. The story lives in
places: half-painted houses, a painted sun still burning on a threshold, a mill wheel turning
in frozen water, footprints in the snow. No real place names are used.

## Pillars

1. **Fast and readable.** Movement and guns come first. A creature is recognised by its
   silhouette and its sound before its colour, even in the dark. If a fight is confusing, the
   lighting or the level is wrong, not the player.
2. **Paint to survive.** The ward is a combat tool on one button, about half a second, never
   a menu and never a chore. A good player shoots and paints in one flow, like a grenade in
   other shooters.
3. **The night village.** A place with its own identity: black timber, white geometric
   ornament, blue snow, warm lanterns, red embroidery. Every screenshot must say "this game"
   without the logo.
4. **Small and finished.** About 4 to 5 hours, every level hand built, every feature complete.
   Better four polished hours than twenty average ones.

## The 30-second loop

1. A door creaks open into a snowed yard. A wolf howls to the left (caption and direction
   arc on screen if subtitles are on). Two bubáci (straw bogeymen) shamble out of a barn.
2. The player backs off and paints a sun ward in the gate (right mouse, 0.5 s). The wolves
   come through the gate, catch fire and scatter. The shotgun finishes them.
3. A striga appears on a roof and starts to erase the ward (a visible grey wash creeping
   over the white lines). The player switches to the revolver and drops her.
4. A limewash bucket and shells wait behind the barn. One house wall has an ornament that
   breaks the pattern of its neighbours: a secret. The axe opens it.
5. The yard is quiet. The music falls back to the drone. The next door needs the iron key
   seen on the church-yard gate from the start of the level.

The long loop: level start, three or four arenas linked by exploration, key and door
structure, secrets, a set piece, the exit, the results card (time, kills, secrets, par).

## Player movement

Units are metres; 1 Godot unit = 1 m. The player capsule is 1.8 m tall with a radius of
0.35 m; eye height 1.6 m. The numbers below are the tuned values of milestone 1; how they
were tuned and against what is in "Feel numbers and how they were tuned" below.

| Value | Number | Reason |
|---|---|---|
| Ground top speed | 10 m/s | Faster than Quake's 320 u/s (about 6.4 to 8 m/s depending on the scale [S10]), slower than ULTRAKILL's walk (16.5 u/s [S12]) so that horror reads and enemies stay visible in the dark |
| Ground acceleration | 0 to top speed in 0.10 s | CULTIC about 0.13 s, Quake about 0.1 s [S32][S33] |
| Ground stop | top speed to 0 in 0.12 s | CULTIC about 0.13 s [S33]; precise strafing around pillars |
| Air control | 70 % of ground acceleration | DUSK's developer: near ground-level control in the air [S34]; 35 % felt committed like Quake |
| Strafe-jump gain | up to 12.5 m/s, then capped | Rewards skill for time trials without breaking level scale |
| Jump height | 1.4 m (clears a 1.0 m fence with room) | Apex at 0.34 s, Quake's apex [S32] |
| Gravity | 24 m/s² up, 32 m/s² down | Heavier fall feels snappy |
| Coyote time | 0.10 s | No lost jumps at ledges |
| Jump buffer | 0.12 s | Jump pressed just before landing still jumps |
| Step height | 0.45 m | Stairs and door sills never stop the player |
| Walkable slope | 45° | Snow drifts are walkable, roofs are not |
| Slide | crouch while running: 14 m/s burst, falls to 10 m/s over 0.6 s, 1.0 s cooldown | Fast reposition, a visible snow spray |
| Crouch | 1.0 m height, 5 m/s | Crawl spaces, secrets |
| Deep snow | 70 % speed, no slide | Only in marked drifts, readable by shape |
| Ice | ground acceleration and stop times x4 | Frozen pond and ice cave only |

No sprint key (always running, as in DUSK and Quake), no stamina, no fall damage, no
mantling. Health does not regenerate.

Mouse: raw input, no smoothing, no acceleration, sensitivity shown also in cm per 360°.
Horizontal FOV default 100° at 16:9 (Hor+ on other aspects), range 75° to 120°.

### Feel numbers and how they were tuned

The owner's feel playtest and a side-by-side session with the real games are gates before
release (plan.md). Until then the numbers were tuned against published facts and frame by
frame study of 60 fps footage of DUSK and CULTIC: short sections re-encoded near lossless,
muzzle flash and refire from the brightness of the gun area, camera kick by phase
correlation on the parts of the picture that are not the gun (checked by eye on cropped
contact sheets), movement from the flow speed of the floor texture with turning subtracted.
One frame is 16.7 ms; each value is about plus or minus one frame. Degrees are worked out
from pixels with an assumed FOV (DUSK 90° horizontal, CULTIC 70° vertical), so they are
rough. Footage: DUSK weapon showcase and a 60 fps playthrough, CULTIC weapon showcase and a
60 fps playthrough [S35].

| Measure | DUSK | CULTIC | Quake (source code) | Wardpaint |
|---|---|---|---|---|
| 0 to 90 % run speed | 233 ms (183 to 317, n=3) | 133 ms (83 to 150, n=3) | about 100 ms | 100 ms |
| 90 % to 10 % on stop | 267 ms (150 to 267, n=3) | 133 ms (117 to 133, n=3) | about 540 ms to 0 | 120 ms |
| Jump apex | not measured | not measured | 0.34 s, 0.81 player heights | 0.34 s, 1.4 m (0.78 heights) |
| Shotgun refire | 900 ms single, 1450 ms super | 333 to 367 ms semi-auto | 500 ms, 700 ms super | 750 ms |
| Muzzle flash sprite | 33 ms (n=10) | 100 ms (83 to 133, n=9) | | 33 ms |
| Muzzle light on the room | 83 ms, fast fade (n=7) | 100 to 133 ms (n=4) | | 90 ms, quadratic fade |
| Camera pitch kick, shotgun | about 3° on frame +1, rising to about 5.5°, back at 600 ms | about 14° one barrel, back at 350 ms | 2° (4° super), 10°/s back | 2.75°, back in 300 ms |
| Shot to first reaction on target | 17 ms (n=7) | 17 to 33 ms (n=2) | | next frame |
| Killing shot to clear death | 83 to 100 ms (n=2) | not measured | | straw burst at once, body gone by 0.55 s |

Results: speeds and stop times match CULTIC, the snappier of the two; jump apex matches
Quake. The old recoil (0.6°) was 3 to 20 times smaller than every reference, the most likely
reason shots would feel weak, and was raised. Air control was doubled toward DUSK, whose
developer describes near full control in the air. Spread is the full cone (6°; DUSK's
shotgun is 9.7° [S36]). Not measured: run speed and jump height of DUSK and CULTIC (no
known geometry in clean clips), their FOVs in the footage (kick degrees may be off by up to
1.5 times), input latency of either game.

Our own clips: the Wardpaint column is the tuned value in code, each one held by a unit
test. Checked against our 60 fps frame sequences of the bot playing level 1
(`tools\autoplay.cmd 1920x1080 level`, three shotgun shots): the picture brightness jumps on
the shot frame and the next (flash sprite, 33 ms), falls on frames +2 and +3 and is back to
the scene level from frame +4 (muzzle light visible for about 67 ms of its 90 ms quadratic
fade); the hit reacts on the next frame. The camera kick could not be measured from these
clips, because the bot keeps turning toward its target while it fires; a still-standing
recording is part of the owner's feel gate.

## Health, armour, pickups

| Item | Effect |
|---|---|
| Health | 100 max; overheal to 150 from the honey cake only, decays 1/s above 100 |
| Herb bundle | +10 health, can overheal by 0 |
| Honey cake | +50 health, can overheal to 150 |
| Sheepskin (armour) | 0 to 100, absorbs 50 % of damage; small patch +25, full coat +100 |
| Limewash bucket | +25 limewash (max 100) |
| Ammo pickups | per type, below |

Pickups are big, glowing, bobbing and audible, the genre convention. A pickup the player
cannot use (full) stays in the world.

## Weapons

Six weapons, one fire mode each. The alternate fire button is always the ward (one rule for
every weapon). Weapons are selected with 1 to 6, the mouse wheel, LB/RB on a pad, or a
weapon wheel held on the pad (Y hold). No reloads, the genre convention since Doom; the
double shotgun shows a reload animation between shots inside its refire time.

| # | Weapon | Role | Damage | Refire | Ammo (max) | Notes |
|---|---|---|---|---|---|---|
| 1 | Valaška (shepherd's axe) | Free fallback, utility | 55, 2-hit combo second swing 70 | 0.45 s | none | 2.2 m reach, 70° arc; breaks barricades and secret walls; kills a bludička in one hit |
| 2 | Pepperbox revolver | Precision, light targets | 24 hitscan | 0.22 s | bullets (150) | 0.6° spread; damage x1.5 on weak points |
| 3 | Double shotgun | Close burst, the core gun | 10 pellets x 8 = 80 | 0.75 s | shells (40) | 6° spread cone, full damage to 8 m, 50 % at 20 m; knockback 4 m/s on light creatures |
| 4 | Nail crank | Sustained mid range | 14 projectile, 900 m/s | 0.1 s (10/s) | nails (200) | Spin-up 0.15 s; nails pin bludičky to walls |
| 5 | Salt pot sling | Area, crowds, vodník | 90 splash, 3 m radius | 0.9 s | salt pots (12) | Arcing lob, bounces once, explodes on creature contact; salt puts out the vodník's water |
| 6 | Bear rifle | Big targets, long range | 150 hitscan, pierces 2 | 1.3 s | bullets, 5 per shot | No zoom; the round leaves a visible trail in falling snow |

Damage falloff, spread and knockback live in data (architecture.md, data-driven weapons).
Weapon unlocks: axe and shotgun in level 1, revolver level 2, nail crank level 5, salt pots
level 7, rifle level 8 (one new weapon at most per level, so each gets its own arena to shine).

Feel rules for every weapon (from Vlambeer's "Art of Screenshake" [S13] and the shotgun
craft notes [S14], filtered by the template's rule that the picture stands still in ordinary
play):

- Sound carries most of the weight: layered shot (mechanical click, body punch, valley
  echo tail that changes by space: house, yard, forest, mountain).
- The view model kicks, the camera does not shake on shots. Recoil is a short view-model
  animation plus a small, fully recovered pitch kick (0.6° shotgun, 0.2° revolver),
  switchable off.
- The weight of a hit belongs to the target: hit flash, knockback, stagger, part breaking
  off (straw, fur tufts, light motes), hit sound per material.
- Muzzle flash: the star burst for 33 ms (2 frames at 60 fps), a real light that fades out
  over 90 ms. Defined in seconds, so it holds at any frame rate.
- Hits show on the next rendered frame: impact bursts and hit flashes are never delayed by an
  animation. A kill reads as unmistakable within 100 ms (straw burst, smoke and fur).
- A short hit pause (40 ms) only on a kill with the shotgun at point blank, at most once a
  second, never on ordinary hits; off with reduced motion.

## Wards

The painter carries limewash (0 to 100) and a brush. Pressing the ward button paints the
selected ward at the aim point: on the floor, on a wall or on a door, within 4 m. The stroke
takes 0.5 s; during it the player moves at 50 % speed and cannot fire, but is never
interrupted. The finished ward is live at once. The ward shape is cycled with Q (pad: Y tap)
or chosen with Shift+1 to 3; the HUD shows the selected shape next to the limewash gauge.

| Ward | Motif | Effect | Cost | Lasts | Size | Unlocked |
|---|---|---|---|---|---|---|
| Sun | rosette with rays | Burns: a creature crossing it catches fire for 3 s, 25 damage/s; bubáci burn twice as long | 20 | 20 s | 1.6 m disc on floor, 1.6 m on a wall | level 1 |
| Knot | interlaced cross | Binds: creatures inside move at 40 % speed, enemy projectiles crossing it slow to 30 % | 15 | 25 s | 2.2 m disc | level 3 |
| Star | eight-point star | Repels: creatures cannot cross it and are pushed back; each push uses one of 8 charges | 30 | 30 s or 8 pushes | 2.4 m line across a doorway or a floor strip | level 6 |

Rules:

1. At most 3 wards live at once. Painting a fourth fades the oldest (it flickers 1 s before).
2. Floor wards act on walkers. Flying creatures (bludičky) and climbers on walls (mora) are
   touched only by wall and door wards. This is shown, not told: the first bludička in level
   2 floats over a burning floor sun.
3. Bosses take the burn and the bind at half strength and are never fully stopped by a star.
4. Creatures fear wards: walkers path around a live ward if another route exists within 1.5x
   the distance (so a ward in a choke point is a real choice for them and for the player).
   As built (`WardDetour`): when a walker's navigation path runs over a live floor ward, it
   tries waypoints on a ring beside the ward and the middles of the open doorways and gates
   of the level, and takes the shortest one whose way does not touch a ward and is at most
   1.5 times the way straight over; otherwise it walks through. Lunges and circling are
   straight moves and ignore it (a sun in the line of a lunge is the counter to a wolf);
   flyers and climbers (`fears_wards` off) are not touched by floor wards at all.
5. Counters on the creature side: the striga erases the nearest ward within 10 m over 2 s
   (visible grey wash, interrupted when she is hit); the vodník's water jets wash out floor
   wards they hit; the mora smears wall wards she crawls over (half their duration).
6. Limewash never strands the player: below 20 it refills slowly to 20 (1 per second), so one
   sun is always reachable. Buckets refill above that.
7. Painting is a world action, not an animation lock: the ward appears as a brush stroke that
   follows the motif's path over 0.5 s, with a wet sound, then a short glow when it goes live.
   A ward painted by the player uses the same ornament renderer as the village houses: the
   player draws the village's own language.
8. The player can walk through own wards safely; a sun ward warms (no effect, a sound and a
   soft light). Wards never hurt the player, so painting at one's own feet is a valid panic
   move.

## Creatures

From public folklore, shown as creatures only: no human victims, no blood, no gore. Their
damage reads through material: straw, fur, light, ash, water. Background notes in
art-bible.md; the lore sources are [S20] to [S25].

| Creature | Folklore root | Silhouette | Behaviour | Counters | HP | First met |
|---|---|---|---|---|---|---|
| Bubák (straw bogeyman) | The bogeyman of Slovak tales; straw like the winter effigy | tall, slumped straw cone with rag strips | Slow walker (3.5 m/s), grabs at 2 m (15), comes in groups of 3 to 8, pours through windows | Burns twice as long in a sun ward; shotgun; axe | 45 | level 1 |
| Wolf | The Carpathian winter wolf | low horizontal wedge, glowing eyes | Packs of 3 to 5 circle at 10 m, then one lunges at a time (20 damage, 13 m/s); the pack flees below 2 members | Sun ward in the line of the lunge; shotgun knockback | 60 | level 1 |
| Bludička (will-o'-wisp) | Lights over bogs that lead travellers astray [S24] | small light with trailing ribbons | Flies 1 to 4 m high, fires slow homing sparks (8), gives a shield glow to creatures within 6 m; drifts away when chased | Revolver, axe (one hit), nails pin them; only wall wards touch them | 20 | level 2 |
| Striga (witch) | Slovak witch of the witches' days [S20] | tall thin figure, hunched shoulders, triangular headscarf, long fingers | Keeps 15 to 25 m away on roofs and walls, throws arcing curse bolts (15, leaves a 2 s slow patch), erases wards within 10 m | Revolver and rifle at range; kill her before relying on wards | 180 | level 3 |
| Mora | The nightmare that sits on the sleeper's chest and enters by the keyhole [S22] | flat, spider-like, long pale hair, almost no light | Invisible outside light except as a dark distortion; comes out of keyholes and cracks; pins the player (12/s) until the player hits her (any attack breaks the pin) | Lanterns and fire reveal her; a star on a door stops her coming through it | 120 | level 5 |
| Vodník | Water spirit keeping drowned souls in lidded pots [S21] | round, heavy, long dripping coat, hat | Slow (4 m/s), water jets (25 and knockback) that wash out floor wards, a hook pull from 12 m; the soul pots on his belt are weak points (x2) and each one shot open staggers him | Salt pots stop his water for 5 s; aim at the pots | 600 | level 7 |
| Alpha wolf | The leader of the white pass | larger wedge with a mane of icicles | Leads a pack: while he lives the pack does not flee and lunges in pairs; howls to call the pack back | Rifle; separate him with a star | 420 | level 8 |

Encounter rules: at most 3 creatures attack at the same time (attack tokens, see
architecture.md); every attack has a wind-up of at least 0.4 s with a sound and a pose;
every projectile is slower than the player (curse bolt 13 m/s, spark 9 m/s); creatures
never spawn in the player's view within 8 m.

### Bludička, striga and alpha wolf, as built

All numbers live in `content/creatures/` and `content/projectiles/`; the proving yard
(`content/levels/arena.json`) has a set piece for each after the wolf pack.

- Bludička: hovers 1 to 4 m above the player's feet and 7 to 13 m away, drifting round
  them and rising and sinking over 3.4 s. A player closer than 6 m makes it back off at
  7 m/s, and it does not shoot then. Sparks fly at 9 m/s and turn up to 70° per second
  toward the player's chest, so a side step at full run beats the first pass. Creatures
  within 6 m of a living wisp take half damage (a cold rim on their outline shows it).
  A nail pins it for 2.5 s to a wall up to 3 m behind it. Floor wards never touch it;
  wall and door wards touch it when its body is level with the ward.
- Striga: keeps 15 to 25 m away. Where the level has perches (roof ridges, wall tops,
  woodpiles: `perches` in the layout) she leaps at 12 m/s to the nearest one in that band
  after 1.2 s, and clings there while the player stays within 3 m of the band; without
  perches she walks. Erasing comes first: the nearest acting ward within 10 m is gone after
  2 s, a hit breaks it off, the wash recedes, and she waits 2 s before trying again. Curse
  bolts fly on the low arc at 13 m/s (gravity 6) and leave a 1.6 m patch for 2 s where they
  land, or under the player's feet on a hit; the player keeps 55 % of their speed there and
  patches never stack.
- Alpha wolf: leads the pack he spawns with. While he lives the pack never breaks, a second
  wolf joins a lunge after 0.25 s (two at once, still within the three attack tokens), and
  he gives the only alert howl. He howls the pack back when a member is more than 18 m from
  the player or has fallen, at most every 7 s; members that hear it know where the player
  is. His breath steams.
### Mora and vodník, as built

Numbers live in `content/creatures/mora.tres`, `vodnik.tres` and
`content/projectiles/water_jet.tres`; both are in the proving yard (`arena.json`, after the
wolf pack: the mora in the barn wall under the barn lamp, the vodník by the well).

- **Mora.** Starts inside her crack or keyhole: no body, nothing can hit her, floor wards do
  not touch her. She comes out (1 s, can be shot) when the player is within 9 m, unless a
  live star touches the place she would come out of. She creeps at 6 m/s, straight at a
  player she sees; her body climbs fences and walls in its way (3.5 m/s up, over the top,
  lets go under a roof or when the goal is behind). On a wall floor wards miss her and each
  wall ward she crawls onto is smeared once per crawl. From 5 m with an attack token: 0.5 s
  wind-up, a 12 m/s leap of up to 6 m, 6 damage on contact, then the pin: the player can
  neither walk nor jump and loses 12 a second until any hit (or a stagger) throws her off
  at 7 m/s. Unseen she is a dark screen distortion with two faint eyes; lanterns, fires,
  ward glows and the muzzle flash reveal her by distance (fast to show, slow to fade), and
  she shows fully when burning, dying or on the player's chest. Death: hair strands.
- **Vodník.** Wades at 4 m/s. Water jet: 0.6 s gulp, then a 13 m/s gravity arc aimed at
  the chest from up to 14 m, 25 damage, knockback 9 m/s plus lift, every 2 s; it washes out
  floor wards where it lands (1.5 m). A live floor ward toward the player within 14 m is
  spat at first. Hook: from 5 to 12 m every 6 s, 0.7 s swing, 5 damage and a pull of 15 m/s
  toward him plus 6 m/s up, missed when the player is out of sight. Three soul pots on the
  belt: a hit on a closed pot deals x2 (instead of the weapon's weak point multiplier),
  opens it for good and staggers him 1.2 s; otherwise only 150 damage at once staggers him,
  and hits do not make him flinch. Salt dries him for 5 s: wind-ups still come, the spit
  comes out empty, the hook still flies. Death: a burst of water.

## Levels

Ten levels in three chapters, plus three boss arenas. Each level introduces at most one
new weapon, one new creature or one new ward, and one new space idea. Classic structure:
keys and locked doors split a level into mid-term goals [S30], loops bring the player back
through earlier spaces from a new side [S31]. Target length on Shepherd (normal) for a
first play, including deaths.

| # | Name | Space and theme | New | Set piece | Minutes |
|---|---|---|---|---|---|
| 1 | The Last Lantern | Lower end of the village: yards, fences, a stream under ice | Axe, shotgun, sun ward; bubák, wolf | The lantern-keeper's sun still burning on a threshold kills the first bubák in front of the player | 12 |
| 2 | Painted Houses | Main street, house interiors, lofts | Revolver; bludička | A street of houses whose ornaments light up one by one as the player relights the lanterns | 20 |
| 3 | The Granary | Vertical granary and barns, ladders, roofs | Knot ward; striga | A striga on the ridge of the granary roof erases the village's own ornaments as she walks | 22 |
| B1 | The Belfry | Wooden bell tower above the village | Boss: the Old Striga | The bell is the weapon: ringing it (shooting the clapper) stuns her for 4 s | 10 |
| 4 | Woodcutters' Path | Forest at night, charcoal kilns, a sawmill yard | Nail crank | Felled trunks roll down a slope through a wolf pack | 20 |
| 5 | Charcoal Burners | Kiln clearing, huts, smoke | Mora | Light is life: the player carries a lantern down a smoky slope; a mora is visible only in its circle | 22 |
| 6 | Frozen Bog | Marsh under ice, reeds, will-o'-wisps leading astray | Star ward; ice movement | The bludičky lead the player on a false path that cracks; the true path is marked by old painted stakes | 22 |
| 7 | The Mill | Water mill interior, gears, mill race, pond | Salt pots; vodník | The player stops and starts the wheel to cross the race and crush a vodník in the gears | 24 |
| B2 | The Mill Pond | Frozen pond, ice floes, the drowned souls' pots on a shelf | Boss: the Vodník of the pond | Breaking his soul pots frees lights that rise and melt the ice under him | 12 |
| 8 | The Shepherd's Hut | Mountain pasture, salaš, sheep pens, snowstorm | Bear rifle; alpha wolf | Visibility drops to 25 m in gusts; the pack hunts by sound, the player hears where they are | 22 |
| 9 | The Ice Cave | Cave of ice columns, an underground stream | All creatures, ice | A cave where every wall is a mirror of ice: wards painted on ice glow through it | 22 |
| 10 | The White Pass | Crags, a rope bridge, the summit path | Everything together | The bonfire of the summit is visible from the whole level and grows nearer | 24 |
| B3 | Morena | The summit, a bonfire, the sky | Boss: Morena, the winter effigy | Painting suns around the bonfire and luring Morena through them; she burns and the first morning comes | 14 |

Total: about 4 hours of levels on Shepherd for a first play, about 4 hours 45 minutes with
deaths and retries (see "Length").

### Level 1, The Last Lantern, as built

The layout is `content/levels/last_lantern.json` (map: `python tools/level_map.py
content/levels/last_lantern.json out/level/map.png`). Ten spaces, each a fight or a breath,
joined by three key and lock pairs (iron key and lodge, chapel key and mill, mill key and
upper gate) and five checkpoints (lodge, mill, square, hill, plus the start). The route runs
south through the lower village, detours west into the graveyard, crosses the mill pond and
the woodyard, and comes back north up the painted street to the hill above the first yards,
so the last arena looks down on where the night began.

| # | Space | Beat | Fight (Shepherd) | Quiet, pickups, story |
|---|---|---|---|---|
| 1 | The painter's shed and the lane | Teach: look, walk, the axe in the stump, the jump fence | none | Workbench, pots and brushes in the shed; the moon through the door; secret 1 (the pen behind boards, the sketch) |
| 2 | The keeper's threshold and the gate | Show the ward, then give it | 1 bubák burned by the keeper's sun, 3 at the gate | Keeper's footprints to the threshold, the dead lantern |
| 3 | Yard and the hunter's lodge | Iron key opens the lodge: the shotgun; checkpoint "lodge" | 2 | Lodge interior with shells laid out; drag marks of straw across the yard |
| 4 | Bridge and pasture | First wolf pack, then bubáci and a second pack | 8 | Haystacks, beehives, the roof shelter (secret 2) |
| 5 | Hive lane | Bubáci pour out of the widow's windows, then the orchard, a pack up the lane | 14 | The cooper's lit house, secret 3 (the hive nook behind boards, a lantern hanging where no one walks) |
| 6 | The graveyard | Bubáci rise between the crosses, wolves from the treeline; the chapel key on the chapel table | 18 | Lit chapel with benches, sheepskin by the altar |
| 7 | The mill pond | The chapel key opens the mill, checkpoint "mill"; the mill key on the table starts a fight on the ice | 16 | The wheel still turning in the frozen race, wolf tracks across the ice |
| 8 | The woodyard across the race | Two packs and bubáci among woodpiles and stumps | 18 | Woodcutter's lit house, sledges, the shelter lantern |
| 9 | The painted street, the square, the baker's end | The village centre: three fights in a row, checkpoint "square" between the first two | 13 + 21 + 10 | Densest ornament of the level, lit windows, the square with well and cross |
| 10 | The upper gate and the hill | The mill key opens the gate; checkpoint "hill"; the last fight around the keeper's lantern on the hill | 35 | View back over the lodge yard; effigies on the hill that read as bubáci from afar |

Pacing rule: no two fights without a walk of at least 15 s between them, except the
street, the square and the baker's end, which are the level's crescendo before the last
breath at the gate. Length is measured by the bot (docs/testing.md): 356 to 563 s of bot time over
the runs of 2026-12-22 and 2026-12-23 (563 s with one death), so 9.5 to 15 minutes at bot time x 1.6 before a player looks for the three secrets, which the bot never
does. The planned first play is 12 minutes, to be checked in playtests.

Why 12 and not 16 (changed 2026-12-23): the level as built holds ten spaces, three key and
lock pairs, five checkpoints, three secrets and 159 creatures, and every space has its own
job. The four missing minutes could only come from more fights in the same spaces or a longer
walk back, which is padding, not content. The owner prefers polish over length, and level 1
is also the teaching level and the first half of the demo: a tighter first level gets a new
player to the revolver and the painted street of level 2 sooner. The minutes go to polish of
what exists (view models, close-up creatures, set dressing) instead.

Bosses:

| Boss | Phases | Learnable rule | Ward use |
|---|---|---|---|
| The Old Striga | 1: erases every ward in the belfry while flying between beams, throws curse bolts. 2 (50 %): spawns bubáci from the straw on the floor. 3 (20 %): the belfry floor breaks, fight on the beams | Ring the bell to stun her; she can erase only one ward at a time | Paint two wards at once so one survives her erasing |
| The Vodník of the pond | 1: hook pulls toward ice holes. 2: floods the floor (floor wards wash out, wall wards matter). 3: drags the player under the ice for 3 s unless a star is painted on the ice in time | Every soul pot freed melts the ice under him; four pots | Stars on the ice block his drag |
| Morena | 1: walks slowly toward the bonfire to put it out, frost waves. 2: tears herself into three straw figures. 3: the whole summit freezes and only the sun wards stay warm | Morena takes real damage only while burning | Sun wards in her path; she must cross them to reach the fire |

## Secrets

- Three secrets per regular level (30 in total), none in boss arenas.
- The tell is visual and fair: an ornament that breaks the pattern of its neighbours, a
  crack in limewash, a draft of snow from a wall, a lantern hanging where no one walks.
- Rewards are resources (limewash, honey cake, sheepskin, ammo) and the counter on the
  results card; finding all three in a level stamps the level on the chapter map. Secrets
  never hold a weapon or a ward the game requires.
- No secret needs a trick that the game does not teach (no rocket jumps).
- A "lost painter's sketch" (one per level, 10) is the collectible that shows a hand-drawn
  page of the ornament system in the extras; this is the only collection.

## Difficulty

Four levels, chosen at a new game and changeable from the pause menu at any time (Game
Accessibility Guidelines: difficulty changeable mid-game [S16]). The highest level warns
that it is not meant for a first play, as DUSK does [S2].

| Name | Damage taken | Creatures | Projectile speed | Limewash cost | Notes |
|---|---|---|---|---|---|
| Pilgrim | 50 % | fewer (data marks spawns as Shepherd+) | 85 % | 75 % | Aim assist on pad at 100 % |
| Shepherd (default) | 100 % | all spawns of Shepherd | 100 % | 100 % | |
| Night Watch | 135 % | adds Night Watch spawns | 110 % | 100 % | |
| Hollow Night | 200 % | adds Night Watch and Hollow Night spawns | 120 % | 150 % | No limewash floor refill |

Hollow Night is meant to be hard but fair: the test bot, which reacts in 180 ms, turns at
a person's speed and uses no pack tactics, finishes level 1 on it within 20 minutes with
3 to 12 deaths (testing.md), and dies on the lower levels not at all.

Spawn masks: each spawn of an encounter names the lowest level it appears on (`"from"` in
the level file: Pilgrim, Shepherd, Night Watch or Hollow Night). Hollow Night adds its own
extra spawns, mostly more of the fast and the ranged creatures of a fight, instead of a
separate "elite" creature variant: one rule, all in data, readable in the level file, and no
second set of creature art or numbers to balance. Changing the level takes effect at once
for damage, projectile speed and limewash, and for spawns from the next wave on; the level
record keeps the easiest level that was played in the run.

## Time trial

- Unlocked per level after finishing it once in the campaign (as built: from the chapter
  screen of the main menu).
- Fixed rules: Shepherd difficulty, the level's own weapon set and full limewash, no
  checkpoints, a fixed random seed. Restart is instant (under 0.5 s, no reload).
- Par time is shown, set the way John Romero set Doom's: our own fastest run rounded, plus
  30 seconds [S5]. Beating par stamps the level.
- Personal best ghost: the best run is recorded and shown as a translucent painter figure.
- Steam leaderboard per level (fastest first), with friends filter. The run carries the build
  version, so a board can be reset when a level changes.
- A time trial run counts creatures as optional: the timer stops at the exit.

## Onboarding

No tutorial screens and no text walls. DUSK starts with a "fake deep end" that teaches by a
safe first fight instead of fifteen minutes of tooltips [S29]; Wardpaint does the same.

1. The first room teaches looking and moving: a lantern on a hook swings toward the door.
2. The axe sits in a stump on the only path; a one-line prompt with the device's glyph
   ("Attack" plus the button) appears the first time only.
3. A fence to jump with a prompt the first time.
4. The first bubák is killed in front of the player by the lantern-keeper's sun still
   burning on a threshold: the ward is shown before it is given.
5. The limewash bucket and brush lie next to that threshold. The next bubáci come through a
   narrow gate with a glyph prompt "Paint". The gate is the perfect place.
6. The shotgun is found before the first wolf pack, in a hunter's lodge with ammo laid out.
7. Prompts never return once the action was used three times; all prompts can be turned off.

## Controls and UX

Keyboard and mouse (all rebindable, including mouse buttons):

| Action | Default |
|---|---|
| Move | W A S D |
| Jump | Space |
| Crouch / slide | Ctrl (hold or toggle in settings) |
| Fire | Left mouse |
| Ward (paint) | Right mouse |
| Next ward shape | Q; Shift+1 to 3 direct |
| Weapons | 1 to 6, mouse wheel, last weapon on X |
| Quick axe | V |
| Use | E |
| Pause | Esc |

Gamepad (Xbox names; PlayStation and Steam Deck glyphs are shown on those devices):

| Action | Default |
|---|---|
| Move / look | left stick / right stick |
| Jump | A |
| Crouch / slide | B (or press left stick) |
| Fire | RT |
| Ward | LT |
| Next ward shape | Y tap; Y hold opens the weapon wheel |
| Prev / next weapon | LB / RB |
| Quick axe | right stick press |
| Use | X |
| Pause | Menu |

Pad aiming:

- Response curve: exponential by default, linear and "precise" (dual zone) choices.
- Inner and outer dead zones, horizontal and vertical sensitivity separate, invert Y.
- **Aim assist (pad only, never with mouse or gyro)**, as described by the Witchfire team
  [S15]: friction (the aim slows to 50 % when the crosshair is within a 2.5° cone of a
  creature's core, easing out to a 6° cone) and a small bullet magnetism for hitscan weapons
  (the impact point moves toward the creature inside a 1.5° cone; never through walls).
  No snapping and no rotation that follows targets. Strength: Off, Low, Standard (default),
  High.
- **Gyro** through Steam Input as a mouse: the GyroWiki rules [S17]: 1:1 natural
  sensitivity, a ratchet button to lift the gyro, no aim assist while the gyro aims, stick
  aiming always available. Flick stick is offered by Steam Input itself for players who want
  it [S18].
- The weapon wheel slows time to 25 % while open (Pilgrim and Shepherd) or does not
  (Night Watch, Hollow Night, time trial). As built: Y held for 0.25 s opens it (a shorter
  press is the ward cycle), six carved boards round the crosshair with slot 1 on top and
  clockwise, each with the weapon's name and ammunition; the right stick points, a weapon not
  carried cannot be pointed at, letting go of Y takes the pointed weapon. Pausing or dying
  closes it and time is always set back (`WeaponWheel`, `WeaponWheelView`).

Steam Deck: every screen works with the Deck's controls and the default configuration, glyphs
match the device, the smallest text stays at 9 px or more at 1280x800 (the template's
minimum is 16 px there), and there is no launcher, as required for Verified [S19].

UI rules: menus use the template's focus model (first focus, visible focus states, back always
on B/Esc). HUD scale 75 % to 150 %. A settings change applies at once.

## Accessibility and comfort

Motion comfort first (Xbox Accessibility Guideline 117 asks for each of these [S26]):

- FOV slider 75° to 120°.
- Head bob 0 to 100 %, default 30 %; view weapon sway 0 to 100 %.
- Camera shake 0 to 100 % (used only for boss moments by the template's rule), landing dip
  on or off, hit pause on or off, recoil pitch kick on or off.
- Always-on centre dot option; no motion blur at all; no chromatic aberration.
- Flash reduction: muzzle and explosion lights capped, the bludička flash dimmed.

Seeing and reading:

- Crosshair: 6 shapes, colour, size, opacity, outline.
- Colour is never the only signal: wards differ by shape and sound; creatures by silhouette
  and sound; pickups by shape. A colour-safe palette switches the danger red and the wisp
  cyan to a safe pair.
- Subtitles and sound captions: creature sounds with direction ("wolf howl, left"), size
  and background options, on by default for captions of important cues.
- Text size, UI scale, high contrast HUD outline.

Playing:

- Every action rebindable on keyboard, mouse and pad; hold or toggle for crouch.
- Difficulty changeable at any time; aim assist strength; auto weapon switch on pickup on/off.
- Game speed is not offered (it would break the time trial and the replays); Pilgrim
  difficulty is the gentle option.

## Audio

- **Music**: a folk-horror score from instruments of the Carpathian region made by us: a
  low overtone flute drone (fujara-like), bowed strings, frame drum, bagpipe-like reeds,
  male choir hums, bells. Three layers per level (explore, tension, fight) crossfade on the
  combat intensity from the encounter director. Boss themes are their own tracks.
- **Creatures** are heard before seen: each has a distinct idle, alert, wind-up and death
  sound family, 3D positioned, with occlusion through walls. A wind-up sound always plays
  at least 0.4 s before the hit.
- **Guns**: layered per space (house, yard, forest, cave, mountain echo). The shotgun is
  the loudest thing in the mix by rule.
- **Wards**: wet brush stroke, a chime when the ward goes live, fire roar for sun burns,
  a low hum for the knot, a bell-like thud for each star push.
- **World**: snow footsteps by depth, ice creaks, wind by altitude, lantern hiss, house
  creaks, distant dogs that stop barking when something is near.
- Mix: voice of creatures and wind-ups above guns, ducking of music during combat peaks,
  a "night" low-pass after big hits only on Pilgrim (to help orientation).

## Demo

Levels 1 and 2 plus the time trial of level 1, about 35 to 45 minutes. The demo save carries
over to the full game. The demo ends on the street of Painted Houses with the first view of
the granary and the striga on its roof.

As built (milestone 3): the demo is the same game exported with the feature tag `demo`
(`tools\export.cmd demo`); `content/demo/demo.tres` names its levels and time trials, and
the demo export presets leave every other campaign level file out. Finishing Painted Houses
in the demo shows the demo end card after the results card: thanks, "the night goes on at
The Granary" with the run and records saved, Wishlist on Steam (the Steam overlay on the
full game's store page, or a toast without Steam) and Back to the menu. The demo writes the
run of The Granary's start into the save at that moment, in the same file and folder as the
full game (`%APPDATA%\Wardpaint\save.json`), so the full game's Continue starts The Granary
with the demo's weapons, wards and ammunition, and the chapter screen shows the demo's
records and time trial. In the demo the Continue button hides a run it cannot play.

## Length

| Part | Minutes (first play, Shepherd) |
|---|---|
| Chapter 1: 3 levels + Belfry | 64 |
| Chapter 2: 4 levels + Mill Pond | 100 |
| Chapter 3: 3 levels + Morena | 82 |
| Deaths, retries, menus (about 15 %) | 37 |
| **Campaign** | **about 4 h 45 min** |
| Secrets hunting, time trials, higher difficulties | several more hours, optional |

Reference: MULLET MADJACK is "around 3-5 hours" [S7]; HROT 4 to 10 hours (aggregator,
unverified) [S6]. The number is checked by bot runs and by real playtests (testing.md).

## Achievements

About 30: finish each chapter on each difficulty, beat each boss without being hit by the
signature move, all secrets per chapter, all sketches, par time per chapter, "burn 100
creatures with sun wards", "finish a level without painting", "finish a level with the axe
only". All are earnable in single player without grinding.

## Not in 1.0

- Multiplayer of any kind, level editor, Steam Workshop.
- Endless, horde or survival modes; New Game+.
- Weapon upgrades, skill trees, cosmetics, shops.
- Quicksave and save anywhere (checkpoints only, see architecture.md).
- Voice acting and dialogue scenes; long cutscenes.
- Photo mode.
- More than 6 weapons, 3 wards, 7 creature types and 3 bosses.
- macOS, consoles, VR, mobile.
- Gore, dismemberment and human enemies.

## Sources

- [S1] DUSK, Wikipedia: https://en.wikipedia.org/wiki/Dusk_(video_game)
- [S2] DUSK difficulty levels (community wiki): https://dusk.fandom.com/wiki/Difficulty?oldid=2836
- [S3] CULTIC on Steam: https://store.steampowered.com/app/1684930/CULTIC/ ; PC Gamer review: https://www.pcgamer.com/games/fps/cultic-review/
- [S4] HROT on Steam: https://store.steampowered.com/app/824600/HROT/ ; PC Gamer review: https://www.pcgamer.com/hrot-review/
- [S5] Doom Wiki, par times and the intermission screen: https://doomwiki.org/wiki/Par_times , https://doomwiki.org/wiki/Intermission_screen
- [S6] HROT aggregate of reviews (vaporlens, unverified length): https://vaporlens.app/app/824600/hrot
- [S7] MULLET MADJACK review, Nintendo World Report: https://www.nintendoworldreport.com/review/75402 ; Steam: https://store.steampowered.com/app/2111190/MULLET_MADJACK/
- [S8] Fallen Aces on Steam: https://store.steampowered.com/app/1411910/Fallen_Aces/ ; Deck Verified update: https://www.gamingonlinux.com/2025/02/fallen-aces-the-crime-noir-fps-is-now-steam-deck-verified-with-the-wheels-of-steel-update
- [S9] ULTRAKILL difficulties: https://ultrakill.wiki.gg/wiki/Difficulties
- [S10] Quake max speed: https://quake.speeddemosarchive.com/quake/qdq/articles/ZigZag/sv_maxspeed.htm ; scale estimate: https://dondeq2.com/2017/07/29/a-real-life-quake-guy/
- [S11] Doom strafe running: https://doomwiki.org/wiki/Straferunning
- [S12] ULTRAKILL movement values: https://ultrakill.wiki.gg/wiki/Stamina
- [S13] Vlambeer "Art of Screenshake": https://gamedeveloper.com/design/vlambeer-co-founder-shares-advice-on-building-better-action-games
- [S14] An ode to the shotgun, PC Gamer: https://www.pcgamer.com/an-ode-to-the-shotgun
- [S15] Witchfire aim assist devblog: https://www.theastronauts.com/2019/02/witchfire-aim-assist
- [S16] Game Accessibility Guidelines, full list: https://gameaccessibilityguidelines.com/full-list/
- [S17] GyroWiki, good gyro controls: http://gyrowiki.jibbsmart.com/blog:good-gyro-controls-part-1:the-gyro-is-a-mouse
- [S18] Flick Stick: https://en.wikipedia.org/wiki/Flick_Stick
- [S19] Steam Deck compatibility review: https://partner.steamgames.com/doc/steamdeck/compat
- [S20] Witches' days, The Slovak Spectator: https://spectator.sme.sk/culture-and-lifestyle/c/under-the-festive-spell
- [S21] Vodník: https://en.wikipedia.org/wiki/Vodyanoy ; TASR on Slovak vodník tales: https://www.teraz.sk/magazin/vodnici-vodnik-trencin-leopoldov-povesti/250875-clanok.html
- [S22] Mora: https://en.wikipedia.org/wiki/Mara_(folklore)
- [S23] Čičmany painted houses: https://slovakia.travel/en/cicmany ; https://alfa.stuba.sk/cicmany-ornaments-in-graphic-and-product-design/
- [S24] Will-o'-the-wisp legends: https://sites.pitt.edu/~dash/willowisp.html
- [S25] Slovak decorative tradition, ÚĽUV and SAV: https://uluv.sk/?p=121223 , https://uesa.sav.sk/en/publications/ornament-a-predmet-dekorativna-tradicia-na-slovensku-2/
- [S26] Xbox Accessibility Guideline 117 (visual distractions and motion): https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/117
- [S29] How DUSK nails the 90s FPS: https://www.gamedeveloper.com/design/more-than-a-throwback-how-i-dusk-i-nails-the-best-parts-of-90s-fps-games
- [S30] Lessons from Doom (keys as mid-term goals): https://www.gamespot.com/articles/three-lessons-today-s-shooters-can-learn-from-doom/1100-6419617
- [S31] Romero's design rules: https://www.doomwiki.org/wiki/John_Romero ; https://www.gamesradar.com/were-still-doomed-how-john-romeros-fps-design-rules-live-on-in-call-of-duty-modern-warfare-3
- [S32] id Software, Quake source code (GPL): sv_user.c, sv_phys.c, pmove.c, view.c, weapons.qc: https://github.com/id-Software/Quake
- [S33] Our frame measurements of CULTIC footage (60 fps): CULTIC - All Weapons Showcase, https://www.youtube.com/watch?v=GLSE9OQiAqE ; CULTIC gameplay 1080p 60 fps, https://www.youtube.com/watch?v=0HwqTmHu3LE
- [S34] DUSK - an interview with David Szymanski, QuakeWorld.nu: https://www.quakeworld.nu/blog/394/dusk-an-interview-with-david
- [S35] Our frame measurements of DUSK footage (60 fps): Dusk All Weapons Showcase, https://www.youtube.com/watch?v=MnkkZMO0y0w ; Dusk gameplay 1080p 60 fps, https://www.youtube.com/watch?v=Dts5t845yv0 ; and S33
- [S36] DUSK Wiki (community), Shotguns and Super Shotgun: https://dusk.fandom.com/wiki/Shotguns , https://dusk.fandom.com/wiki/Super_Shotgun

Not verified (could not be read, kept out of the numbers above): HowLongToBeat lengths of
the comparables, official Deck badges of DUSK, HROT and MULLET MADJACK, Slovak-specific lore
for wolves and for the meaning of the sun, star and rosette motifs.
