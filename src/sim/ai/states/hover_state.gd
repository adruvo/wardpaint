class_name HoverState
extends BrainState
## A flyer (the bludička) hangs in the air between keep_min and keep_max from the player,
## hover_min to hover_max above their feet, drifting round them and rising and sinking
## slowly. A player who comes closer than its shy distance makes it back away fast; it
## spits a spark whenever its attack is ready.

## Seconds of one slow rise and fall through the hover band.
const BOB_SECONDS: float = 3.4
## How far ahead round the player it aims, as a share of its speed over the radius.
const LEAD: float = 0.6

var _side: float = 1.0
var _phase: float = 0.0


func enter(context: BrainContext) -> void:
	_side = 1.0 if context.rng.chance(0.5) else -1.0
	_phase = context.rng.range_float(0.0, TAU)
	intent().animation = &"move"


func step(context: BrainContext) -> StringName:
	var def: CreatureDef = creature().def
	if not brain.perception.remembers(def.memory_seconds):
		return &"idle"
	var player: Vector3 = context.player_position
	var offset: Vector3 = creature().position - player
	offset.y = 0.0
	if offset.length_squared() < 0.01:
		offset = Vector3.FORWARD
	var distance: float = offset.length()
	var shy: bool = distance < def.shy_distance
	var radius: float = def.keep_max if shy else clampf(distance, def.keep_min, def.keep_max)
	var speed: float = def.run_speed if shy else def.walk_speed
	var lead: float = speed / maxf(radius, 1.0) * LEAD
	var angle: float = atan2(offset.x, offset.z) + _side * lead
	var rise: float = 0.5 + 0.5 * sin(time * TAU / BOB_SECONDS + _phase)
	var height: float = lerpf(def.hover_min, def.hover_max, rise)
	# Chasing a point that runs ahead on a circle settles 1 / cos(lead) outside it.
	var goal: Vector3 = player + Vector3(sin(angle), 0.0, cos(angle)) * radius * cos(lead)
	goal.y = player.y + height
	intent().go(goal, speed, &"move", true)
	intent().look_at_point(player)
	if not shy and may_shoot(context):
		return &"windup"
	return &""
