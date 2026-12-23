class_name WeaponDef
extends Resource
## One weapon (docs/architecture.md, data-driven content). Numbers a designer tunes live
## here and nowhere in code.

## HITSCAN: one ray per pellet. PROJECTILE: fast straight shots (nails). LOB: a thrown body
## that falls, bounces and bursts (salt pots).
enum FireKind { MELEE, HITSCAN, HITSCAN_PELLETS, PROJECTILE, LOB }

@export var id: StringName = &""
@export var name_key: String = ""
@export var slot: int = 1
@export var fire_kind: FireKind = FireKind.HITSCAN
@export var damage: float = 10.0
## Second hit of a melee combo (0 = no combo).
@export var combo_damage: float = 0.0
@export var pellets: int = 1
## Full angle of the spread cone in degrees.
@export var spread_degrees: float = 0.0
@export var falloff_start: float = 1000.0
@export var falloff_end: float = 1000.0
@export var falloff_min: float = 1.0
@export var max_range: float = 120.0
@export var refire_seconds: float = 0.5
## Seconds the trigger must be held before the first shot (the nail crank winds up).
@export var spin_up_seconds: float = 0.0
## Melee: time from the press to the moment the blade connects.
@export var hit_delay: float = 0.0
## Melee reach in metres and the horizontal arc in degrees.
@export var reach: float = 0.0
@export var arc_degrees: float = 0.0
@export var ammo_type: StringName = &""
@export var ammo_per_shot: int = 0
## Speed given to a light creature by a full hit, metres per second.
@export var knockback: float = 0.0
@export var weak_point_multiplier: float = 1.0
## Creatures one round passes through before it stops in the next (0: stops in the first).
@export var pierce: int = 0
## PROJECTILE and LOB: what flies (speed, gravity, bounces, splash), and the extra pitch the
## throw starts with above the aim.
@export var projectile: ProjectileDef
@export var launch_pitch_degrees: float = 0.0
## A kill at point blank may get the 40 ms hit pause (only the shotgun, gdd "Feel rules").
@export var point_blank_pause: bool = false
@export var raise_seconds: float = 0.2
@export var lower_seconds: float = 0.12
## Pitch kick of the camera on a shot, degrees, fully recovered (setting can turn it off).
@export var recoil_pitch_degrees: float = 0.0
@export var recoil_recover_seconds: float = 0.12
## Radius in metres in which creatures hear the shot.
@export var noise_radius: float = 30.0
## Size of the muzzle flash (1: the shotgun's), 0 for a weapon without one (the sling).
@export var muzzle_flash: float = 1.0
## The round leaves a visible trail through the falling snow (the bear rifle).
@export var trail: bool = false
@export var view_model: String = ""
## Where the view model sits on screen: turned round the eye (pitch, yaw, roll in degrees;
## negative yaw moves it right and turns its barrel to point more ahead, negative pitch
## moves it down), then shifted in metres (x right, y up, z back). Every weapon shares the
## view model FOV and scale; this only frames it in the lower right with the centre third
## of the screen clear (docs/art-bible.md "View models").
@export var view_turn_degrees: Vector3 = Vector3.ZERO
@export var view_offset: Vector3 = Vector3.ZERO
@export var fire_sound: StringName = &""
@export var tail_sound: StringName = &""
@export var reload_sound: StringName = &""
## Seconds after the shot the reload sound plays (inside the fire clip, gdd "no reloads").
@export var reload_sound_delay: float = 0.0
## Loop while the weapon spins (the nail crank's gears).
@export var spin_sound: StringName = &""
## Empty click when out of ammo.
@export var empty_sound: StringName = &""


func uses_ammo() -> bool:
	return ammo_per_shot > 0 and ammo_type != &""


func is_projectile() -> bool:
	return fire_kind == FireKind.PROJECTILE or fire_kind == FireKind.LOB
