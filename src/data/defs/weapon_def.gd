class_name WeaponDef
extends Resource
## One weapon (docs/architecture.md, data-driven content). Numbers a designer tunes live
## here and nowhere in code.

enum FireKind { MELEE, HITSCAN, HITSCAN_PELLETS }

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
@export var raise_seconds: float = 0.2
@export var lower_seconds: float = 0.12
## Pitch kick of the camera on a shot, degrees, fully recovered (setting can turn it off).
@export var recoil_pitch_degrees: float = 0.0
@export var recoil_recover_seconds: float = 0.12
## Radius in metres in which creatures hear the shot.
@export var noise_radius: float = 30.0
@export var view_model: String = ""
@export var fire_sound: StringName = &""
@export var tail_sound: StringName = &""
@export var reload_sound: StringName = &""


func uses_ammo() -> bool:
	return ammo_per_shot > 0 and ammo_type != &""
