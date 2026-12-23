class_name ProjectileDef
extends Resource
## Something thrown or shot that flies through the world for a while: the nail crank's
## nails, the salt pots, the bludička's sparks and the striga's curse bolts
## (docs/architecture.md, "Projectiles"). The damage comes from whoever launched it.

@export var id: StringName = &""
## Launch speed in metres per second and gravity in metres per second squared.
@export var speed: float = 100.0
@export var gravity: float = 0.0
## Radius of the flying body against creatures, the player and walls, metres.
@export var radius: float = 0.02
## Bounces off the world before the next touch stops it, and the share of speed kept.
@export var bounces: int = 0
@export var bounce_keep: float = 0.45
## Seconds it flies before it bursts or drops: nothing flies forever.
@export var lifetime: float = 2.0
## Splash: full damage at the centre falling to splash_min at the radius (0: no splash).
@export var splash_radius: float = 0.0
@export var splash_min: float = 1.0
## Speed given outward to light creatures by a full splash, metres per second.
@export var splash_knockback: float = 0.0
## True when a lifetime ending in the air still bursts (a pot), false when it just drops.
@export var bursts_on_expiry: bool = false
## What the view draws in flight, and the sounds of a bounce and a burst.
@export var look: StringName = &""
@export var bounce_sound: StringName = &""
@export var burst_sound: StringName = &""

## A nail pins a creature that can be pinned to the wall behind it.
@export var pins: bool = false
## Degrees per second a creature's shot turns toward the player (the spark homes).
@export var homing_degrees: float = 0.0
## Where a creature's shot lands it leaves a patch that slows the player to patch_slow of
## their speed for patch_seconds within patch_radius (the curse bolt).
@export var patch_seconds: float = 0.0
@export var patch_radius: float = 0.0
@export var patch_slow: float = 1.0
## Creature throws: speed a hit gives the player away from the thrower (the water jet's
## knockback) and its upward part.
@export var push_speed: float = 0.0
@export var push_lift: float = 0.0
## Water: washes out the floor wards within the splash radius where it lands (docs/gdd.md
## "Wards" rule 5).
@export var washes_wards: bool = false
## Salt: a burst stops the water of the creatures it splashes (the vodník, gdd: 5 s).
@export var douses: bool = false


func splashes() -> bool:
	return splash_radius > 0.0
