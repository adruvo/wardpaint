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
## Closest distance it starts from (the hook is no use at arm's length).
@export var min_range: float = 0.0
## Thrown attacks: what flies (the vodník's water jet, the bludička's spark, the striga's
## curse bolt) and where it leaves the body, from
## the feet in the creature's frame (x right, y up, z ahead).
@export var projectile: ProjectileDef
@export var launch_offset: Vector3 = Vector3.ZERO
## Speed given to the player when it connects, toward the creature for a pull (the hook),
## and the upward part that lifts the player off the snow.
@export var push_speed: float = 0.0
@export var push_lift: float = 0.0
## Damage per second while the attack holds the player down (the mora's pin).
@export var hold_dps: float = 0.0


func is_ranged() -> bool:
	return projectile != null
