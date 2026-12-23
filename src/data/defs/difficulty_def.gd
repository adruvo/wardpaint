class_name DifficultyDef
extends Resource
## One difficulty level (docs/gdd.md, "Difficulty"). Chosen at a new game and changeable at
## any time from the pause menu; the encounters read `level` against each spawn's mask.

enum Level { PILGRIM, SHEPHERD, NIGHT_WATCH, HOLLOW_NIGHT }

@export var id: StringName = &""
@export var level: Level = Level.SHEPHERD
@export var name_key: String = ""
## One line under the name in the picker: what changes.
@export var description_key: String = ""
## Multiplier of the damage the player takes.
@export var damage_taken: float = 1.0
## Multiplier of the speed of creature projectiles.
@export var projectile_speed: float = 1.0
## Multiplier of the limewash a ward costs.
@export var limewash_cost: float = 1.0
## Rule 6 of the wards: limewash below 20 refills slowly to 20.
@export var limewash_floor: bool = true
## The pad's aim assist is at least this strong here (AimAssist.Strength; Standard is the
## full 100 %), unless the player switched it off.
@export var aim_assist_floor: int = 0
## Time slows to a quarter while the pad's weapon wheel is open (gdd "Pad aiming").
@export var wheel_slows: bool = false
## The picker warns that this level is not meant for a first play.
@export var warn_first_play: bool = false
