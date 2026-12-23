# Audio

Every sound and all music here is made from numbers by `art/audio/build_audio.py` (no recordings, no sample
packs); it is our own work under the licence of this repository. Rebuild from the repository root:

```
python art/audio/build_audio.py assets/audio [name ...]
```

Sound effects: `sfx/<name>.wav`, 16-bit 44.1 kHz, mono unless marked stereo. Music: `music/<name>.ogg`,
Vorbis, stereo. Levels are set for volume 1.0: the shotgun peaks at -1 dBFS, creature wind-ups at -3,
footsteps at -14, UI about -12; music at about -16 LUFS. The three level layers (explore, tension,
fight) have the same length (96 s), tempo (80 BPM), key (D dorian) and start, so they play in sync.
Loops are seamless: import WAV loops with loop mode Forward and OGG music with loop on.

## Sound effects

| name | seconds | loop | what it is |
|---|---|---|---|
| alpha_alert | 0.60 | no | Deep chesty bark of the alpha wolf, lower than a wolf's |
| alpha_attack | 0.45 | no | Heavy lunge: claws in snow and a crushing snap |
| alpha_death | 1.80 | no | Long falling groan, the body drops into snow, breath fades |
| alpha_hit_1 | 0.50 | no | Short angry grunt, no yelp |
| alpha_hit_2 | 0.50 | no | Grunt variant with a snarl |
| alpha_howl | 2.80 | no | Low commanding howl that calls the pack back |
| alpha_idle_1 | 1.80 | no | Deep rumbling growl with a frosty breath |
| alpha_idle_2 | 1.80 | no | Growl variant |
| alpha_windup | 0.55 | no | Rising snarl, loudest alpha sound |
| axe_hit_ash | 0.40 | no | Axe into a striga: dry crack and a puff of ash |
| axe_hit_fur | 0.40 | no | Axe into a wolf: meaty thud and fur |
| axe_hit_light | 0.40 | no | Axe through a bludička: glassy shatter and a chime |
| axe_hit_snow | 0.40 | no | Axe into snow: soft thump and spray |
| axe_hit_straw | 0.45 | no | Axe into a bubák: thud and straw crunch |
| axe_hit_wood | 0.50 | no | Axe chop into wood: knock, blade ring, splinters |
| axe_swing_1 | 0.30 | no | Valaška whoosh, lower |
| axe_swing_2 | 0.30 | no | Valaška whoosh, higher |
| bludicka_alert | 0.60 | no | Bright two-note chime when a wisp notices you |
| bludicka_attack | 0.40 | no | Soft pop as a spark leaves the wisp |
| bludicka_death | 1.20 | no | The light shatters into tinkling motes that fade |
| bludicka_hit_1 | 0.40 | no | Glassy ring with a wobble |
| bludicka_hit_2 | 0.40 | no | Ring variant |
| bludicka_idle_1 | 1.50 | no | Faint cold hum with a slow shimmer |
| bludicka_idle_2 | 1.50 | no | Hum variant |
| bludicka_windup | 0.55 | no | Rising shimmer as the wisp gathers its light |
| bubak_alert | 1.00 | no | Straw jolt, sucked-in breath that stops dead, hiss |
| bubak_attack | 0.35 | no | Grab swish and straw |
| bubak_death | 1.50 | no | Straw burst, collapse, catching fire |
| bubak_hit_1 | 0.55 | no | Straw burst, rope snap, choked breath |
| bubak_hit_2 | 0.55 | no | Hit variant |
| bubak_idle_1 | 1.50 | no | Straw rustle, creaking rope, slow wrong breath |
| bubak_idle_2 | 1.50 | no | Idle variant, higher breath |
| bubak_step_1 | 0.30 | no | Straw shuffle in snow |
| bubak_step_2 | 0.30 | no | Straw shuffle in snow |
| bubak_windup | 0.60 | no | Rising rasping inhale, loudest bubák sound |
| checkpoint | 1.50 | no | Small church bell far away and a warm D major chord |
| crank_empty | 0.35 | no | Crank turned dry: ratchet clacks, no nails (stereo) |
| crank_spin | 1.00 | yes | Nail crank drum turning: gear teeth 32 times a second over a low wooden rumble (stereo) |
| creature_ignite | 0.80 | no | Whoosh as a creature catches fire |
| curse_burst | 0.80 | no | Curse bolt landing: hollow thump and a sour hiss |
| dog_bark_far | 1.00 | no | Two barks of a dog far down the valley |
| door_creak | 1.50 | no | Wooden door creaking open |
| door_locked | 0.80 | no | Locked door rattled twice |
| fire | 4.00 | yes | Hearth crackle in a room |
| gate_open | 2.00 | no | Latch, long creak, snow drag, gate hits the post |
| ice_creak | 1.50 | no | Groaning ice with a falling ping |
| impact_ash_1 | 0.30 | no | Shot into a striga: dull thud and dry rustle |
| impact_ash_2 | 0.30 | no | Ash impact variant |
| impact_fur_1 | 0.40 | no | Shotgun pellets into a wolf: thick wet thuds |
| impact_fur_2 | 0.40 | no | Shotgun pellets into a wolf: thick wet thuds |
| impact_hair_1 | 0.40 | no | Shotgun pellets into a mora: soft thud, strands spraying, hair swish |
| impact_hair_2 | 0.40 | no | Shotgun pellets into a mora: soft thud, strands spraying, hair swish |
| impact_light_1 | 0.30 | no | Shot into a wisp: bright glassy tick |
| impact_light_2 | 0.30 | no | Light impact variant |
| impact_snow_1 | 0.35 | no | Shotgun pellets into snow: puffs and spray |
| impact_snow_2 | 0.35 | no | Shotgun pellets into snow: puffs and spray |
| impact_straw_1 | 0.40 | no | Shotgun pellets into a bubák: thick thump and straw |
| impact_straw_2 | 0.40 | no | Shotgun pellets into a bubák: thick thump and straw |
| impact_water_1 | 0.40 | no | Shotgun pellets into a vodník: wet slap, squelch, water spraying from the coat |
| impact_water_2 | 0.40 | no | Shotgun pellets into a vodník: wet slap, squelch, water spraying from the coat |
| impact_wood_1 | 0.35 | no | Shotgun pellets into wood: ticks and splinters |
| impact_wood_2 | 0.35 | no | Shotgun pellets into wood: ticks and splinters |
| jump | 0.35 | no | Cloth whoosh, short breath, push-off crunch |
| land_hard | 0.50 | no | Heavy landing: thump, crunch, gear rattle, grunt |
| land_soft | 0.30 | no | Small landing in snow |
| lantern | 3.00 | yes | Lantern hiss and flicker |
| level_exit | 2.00 | no | Drum, two bells, rising warm chord |
| mora_alert | 0.90 | no | Sharp breath drawn in through the teeth, hair whip, short hiss out |
| mora_attack | 0.45 | no | Lunge whoosh, hair swish, a huff of breath |
| mora_death | 1.50 | no | Hiss running out, falling apart into the dry rustle of loose hair |
| mora_emerge | 1.00 | no | Squeezing out of a keyhole: door groan, hair sliding through the gap, joints cracking |
| mora_hit_1 | 0.50 | no | Pained whistling hiss |
| mora_hit_2 | 0.50 | no | Hit variant, higher |
| mora_idle_1 | 1.60 | no | Whispered almost-words, hair rustle, nails ticking on wood |
| mora_idle_2 | 1.60 | no | Idle variant: slow rasping breaths in and out |
| mora_pin | 1.20 | no | Her weight thumping onto the chest, then a pressing, choking hiss |
| mora_windup | 0.60 | no | Breathy hiss rising for half a second, then dead silence, loudest mora sound |
| nail_fire | 0.20 | no | One nail driven out by the spring: dull thwack, iron hiss, rattle (stereo) |
| pickup_armour | 0.80 | no | Wool and creaking leather, low chime |
| pickup_bullets | 0.80 | no | Paper cartridge pack picked up: rustle and brass clink |
| pickup_health | 0.80 | no | Clay bottle clink, slosh, two-note chime |
| pickup_key | 0.60 | no | Iron keys jingling, chime |
| pickup_limewash | 0.80 | no | Liquid slosh with bubbles, bright chime |
| pickup_nails | 0.80 | no | Box of nails picked up: loose metal rattle |
| pickup_pots | 0.80 | no | Salt pots picked up: clay knock and a salt hiss |
| pickup_shells | 0.80 | no | Two shells clack, pouch, bright chime |
| pickup_ward | 1.00 | no | A new ward shape learned: soft bell over a brush stroke |
| pickup_weapon | 1.00 | no | Weapon handled, rising four-bell chime over a warm low drone |
| player_death | 1.50 | no | Hit, falling groan, knees and body into snow |
| player_hurt_1 | 0.45 | no | Pained exhale and a body thud |
| player_hurt_2 | 0.45 | no | Pained exhale and a body thud, other vowel |
| pot_bounce | 0.30 | no | Salt pot off a wall: hollow clay knock |
| pot_burst | 0.90 | no | Salt pot breaking: shards, a dry hiss of grains, a soft thump |
| results_stamp | 0.70 | no | Wooden stamp thud with a bright ring |
| results_tick | 0.08 | no | Brush tick for counting numbers |
| revolver_empty | 0.20 | no | Pepperbox hammer on a spent barrel (stereo) |
| revolver_fire | 0.40 | no | Pepperbox shot: dry crack, lighter than the shotgun (stereo) |
| revolver_tail_house | 0.70 | no | Pepperbox shot tail between houses (stereo) |
| revolver_tail_yard | 1.60 | no | Pepperbox shot tail over open snow (stereo) |
| revolver_turn | 0.30 | no | Pepperbox barrel cluster turning one chamber: ratchet and lock click (stereo) |
| rifle_bolt | 0.75 | no | Bear rifle bolt timed to the view model: lift, back with the case thrown, forward, down (stereo) |
| rifle_empty | 0.25 | no | Bear rifle trigger on an empty chamber (stereo) |
| rifle_fire | 0.70 | no | Bear rifle shot: deep boom with a long low end (stereo) |
| rifle_tail_house | 1.10 | no | Bear rifle tail between houses (stereo) |
| rifle_tail_yard | 2.80 | no | Bear rifle tail over open snow, a long roll (stereo) |
| secret_found | 1.50 | no | Cimbalom run up the D dorian scale with a bell |
| shotgun_empty | 0.20 | no | Dry hammer click, no shells (stereo) |
| shotgun_fire | 0.50 | no | Double shotgun near layer: hammer click, broadband crack, low body thump, short iron ring (stereo) |
| shotgun_reload | 0.75 | no | Break open 0.22, shells eject 0.28, shells in 0.42 and 0.52, snap shut 0.62 (stereo) |
| shotgun_tail_house | 0.90 | no | Indoor tail played with shotgun_fire: small log room (stereo) |
| shotgun_tail_yard | 2.20 | no | Outdoor tail played with shotgun_fire: ground bounce, house and hill slaps, each duller (stereo) |
| slide | 0.60 | no | Snow spray slide |
| sling_empty | 0.30 | no | Sling swung with no pot: leather whoosh only (stereo) |
| sling_load | 0.40 | no | Salt pot taken from the bag into the pouch: cloth and a clay knock (stereo) |
| sling_throw | 0.45 | no | Sling throw: rising whoosh and the snap of the cord (stereo) |
| spark_burst | 0.40 | no | Spark hitting something: short crackle and a chime |
| step_snow_1 | 0.36 | no | Footstep in cold crunchy snow |
| step_snow_2 | 0.36 | no | Footstep in cold crunchy snow |
| step_snow_3 | 0.36 | no | Footstep in cold crunchy snow |
| step_snow_4 | 0.36 | no | Footstep in cold crunchy snow |
| step_wood_1 | 0.40 | no | Footstep on floorboards |
| step_wood_2 | 0.40 | no | Footstep on floorboards |
| striga_alert | 0.60 | no | Sharp hiss through teeth |
| striga_attack | 0.40 | no | Throw: cloth swish and a spat word |
| striga_death | 1.40 | no | Choked wail, cloth collapsing, ash settling |
| striga_hit_1 | 0.42 | no | Rasping cry |
| striga_hit_2 | 0.42 | no | Cry variant |
| striga_idle_1 | 1.60 | no | Low muttering, words you cannot make out |
| striga_idle_2 | 1.60 | no | Muttering variant |
| striga_leap | 0.50 | no | Skirts snapping in the air and a soft landing |
| striga_windup | 0.60 | no | Rising chant, loudest striga sound |
| ui_back | 0.22 | no | Two wood block knocks, falling |
| ui_click | 0.15 | no | Hollow wood block |
| ui_confirm | 0.60 | no | Wood block and small bell |
| ui_error | 0.30 | no | Two muffled low knocks |
| ui_hover | 0.07 | no | Tiny high wood tick |
| vodnik_alert | 1.20 | no | Deep bellow through a throat full of water |
| vodnik_attack | 0.50 | no | Lip pop and a pressurised gush of spat water |
| vodnik_death | 2.00 | no | Groan, the heavy body falling, water bursting out and running away, pots clinking, drips |
| vodnik_douse | 1.00 | no | Salt fizzing and hissing on wet skin, the gurgle choking off |
| vodnik_hit_1 | 0.60 | no | Wet grunt, slap and slosh |
| vodnik_hit_2 | 0.60 | no | Hit variant, higher grunt |
| vodnik_hook | 0.60 | no | Hook thrown: heavy whoosh, rope paying out, hard snap, spray |
| vodnik_hook_windup | 0.70 | no | Wet rope whirled overhead faster and faster, sleeve flapping, drops flung off |
| vodnik_idle_1 | 2.00 | no | Low wet hum, throat gurgle, drips off the coat |
| vodnik_idle_2 | 2.00 | no | Idle variant, higher hum |
| vodnik_pot | 1.00 | no | Soul pot lid cracking off, the soul rising as a breathy whistle and cold chimes |
| vodnik_windup | 0.70 | no | Big gulping inhale with rising bubbles, cut off dead, loudest vodník sound |
| ward_bell | 1.40 | no | Star ward push: a struck bell and a short shove of air |
| ward_bind | 0.90 | no | A creature steps into a knot: cold falling chime and a tightening creak |
| ward_brush | 0.50 | no | Wet limewash brush stroke |
| ward_burn | 2.00 | yes | Sun ward fire roar with crackle |
| ward_erase | 1.20 | no | A striga erasing a ward: dry rag rasp and a low falling whine |
| ward_fade | 1.00 | no | Ward fizzles out |
| ward_hum | 2.40 | yes | A knot holding: low cold breathing drone with a little frost crackle |
| ward_invalid | 0.32 | no | Muffled two-knock denial |
| ward_live | 1.20 | no | Ward goes live: bright chime over a low warm bloom |
| ward_smear | 0.60 | no | A mora dragging claws through wall paint: slick squelch and a scratch |
| ward_warm | 0.90 | no | Soft warm whoosh, player standing in their own sun |
| ward_wash | 1.00 | no | Water over limewash: a splash, the paint running off in a hiss |
| water_splash | 0.60 | no | A thrown water jet landing and spattering out |
| weapon_raise | 0.40 | no | Cloth and a metal clack when a weapon comes up |
| wind | 12.00 | yes | Cold mountain wind with gusts and whistle (stereo) |
| wolf_alert | 0.50 | no | Short bark |
| wolf_attack | 0.40 | no | Lunge and snap of jaws |
| wolf_death | 1.50 | no | Yelp, fall into snow, whines, last breath |
| wolf_growl | 2.00 | yes | Low growl while circling, two breaths per loop |
| wolf_hit_1 | 0.50 | no | Pained yelp into a snarl |
| wolf_hit_2 | 0.50 | no | Yelp variant |
| wolf_howl | 2.50 | no | Long howl with a second wolf joining, valley echo |
| wolf_step_1 | 0.25 | no | Paws in snow |
| wolf_step_2 | 0.25 | no | Paws in snow |
| wolf_windup | 0.50 | no | Rising snarl, loudest wolf sound |

## Music

| name | seconds | loop | what it is |
|---|---|---|---|
| music_explore | 96.00 | yes | Layer 1: fujara-like overtone drone, open fifths on D, sparse strings, distant bells, the motif on the flute |
| music_fight | 96.00 | yes | Layer 3: drone and strings plus driving frame drums, reed drone, reed motif in minor, bowed bass ostinato |
| music_menu | 60.00 | yes | Menu theme at 64 BPM: drone, slow strings, motif on flute, cimbalom echo, bells |
| music_tension | 96.00 | yes | Layer 2: drone and strings plus slow frame drum, tremolo strings, male choir hum, motif hummed |
| stinger_death | 2.50 | no | Heavy drum, low strings cluster, muffled bell |
| stinger_results | 4.00 | no | Warm resolution, A to D major, flute lands on D |
