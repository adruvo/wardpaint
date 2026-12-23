class_name AttackDef
extends Resource
## One creature attack: a readable wind-up, a short active window, a recovery.

@export var id: StringName = &""
## Distance from which the creature starts the wind-up.
@export var start_range: float = 2.0
## Distance within which the active window hurts the player.
@export var hit_range: float = 2.2
@export var windup_seconds: float = 0.5
@export var active_seconds: float = 0.15
@export var recovery_seconds: float = 0.8
@export var damage: float = 10.0
## Lunge speed during the active window (0 = stands still).
@export var lunge_speed: float = 0.0
## Longest lunge in metres.
@export var lunge_distance: float = 0.0
@export var cooldown_seconds: float = 1.0
## A ranged attack throws this from launch_height above the feet (the bludička's spark,
## the striga's curse bolt); null for a grab or a lunge.
@export var projectile: ProjectileDef
@export var launch_height: float = 1.5


func is_ranged() -> bool:
	return projectile != null
