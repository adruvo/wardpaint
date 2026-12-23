class_name WardDef
extends Resource
## One ward (docs/gdd.md, "Wards"). The motif id is shared with the ornament atlas.

enum Effect { BURN, BIND, REPEL }
## DISC: a round motif. LINE: a strip of motifs across a doorway or a path.
enum Shape { DISC, LINE }

@export var id: StringName = &""
@export var name_key: String = ""
@export var motif: StringName = &""
## Key of the direct choice (Shift+1 to 3) and the order of the cycle.
@export var slot: int = 1
@export var effect: Effect = Effect.BURN
@export var shape: Shape = Shape.DISC
@export var cost: float = 20.0
@export var lifetime: float = 20.0
## Disc: diameter in metres. Line: length across the path.
@export var size: float = 1.6
## Line: width of the strip in metres (motifs along it are this wide).
@export var width: float = 0.0
@export var paint_seconds: float = 0.5
@export var max_distance: float = 4.0
## Burn: seconds a creature burns after touching the ward, damage per second.
@export var burn_seconds: float = 3.0
@export var burn_dps: float = 25.0
## Bind: speed of creatures inside, and of creature projectiles crossing it.
@export var bind_speed: float = 1.0
@export var bind_projectiles: float = 1.0
## Repel: pushes it can give before it is spent, and the push speed in metres per second.
@export var charges: int = 0
@export var push_speed: float = 0.0
## Seconds before the end the ward flickers to warn.
@export var warn_seconds: float = 1.0
## Steepest floor in degrees that still counts as floor; steeper is a wall up to 100.
@export var floor_max_degrees: float = 40.0
## Colour of its glow when live (warm for the sun, pale blue for the knot, white for the star).
@export var glow_color: Color = Color("ffb870")
## Loop while live (fire roar, low hum; empty for none) and the sound of one effect.
@export var live_sound: StringName = &""
@export var effect_sound: StringName = &""


## Half the extent across the strip (line) or the radius (disc).
func half_width() -> float:
	return width * 0.5 if shape == Shape.LINE else size * 0.5
