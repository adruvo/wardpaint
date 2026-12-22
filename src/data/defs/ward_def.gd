class_name WardDef
extends Resource
## One ward (docs/gdd.md, "Wards"). The motif id is shared with the ornament atlas.

enum Effect { BURN, BIND, REPEL }

@export var id: StringName = &""
@export var name_key: String = ""
@export var motif: StringName = &""
@export var effect: Effect = Effect.BURN
@export var cost: float = 20.0
@export var lifetime: float = 20.0
## Diameter of the disc in metres.
@export var size: float = 1.6
@export var paint_seconds: float = 0.5
@export var max_distance: float = 4.0
## Burn: seconds a creature burns after touching the ward, damage per second.
@export var burn_seconds: float = 3.0
@export var burn_dps: float = 25.0
## Seconds before the end the ward flickers to warn.
@export var warn_seconds: float = 1.0
## Steepest floor in degrees that still counts as floor; steeper is a wall up to 100.
@export var floor_max_degrees: float = 40.0
