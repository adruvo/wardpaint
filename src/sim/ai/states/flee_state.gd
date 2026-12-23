class_name FleeState
extends BrainState
## Runs away from the player: a burning wolf scatters until the fire is out; a broken
## pack leaves the fight for good once far enough away.

const GONE_DISTANCE: float = 18.0
const GONE_SECONDS: float = 3.0
## A broken pack's wolf that gains less than CORNER_GAIN metres from the player in
## CORNER_SECONDS is cornered and fights.
const CORNER_SECONDS: float = 3.0
const CORNER_GAIN: float = 1.0

var _best_distance: float = 0.0
var _since_gain: float = 0.0


func enter(context: BrainContext) -> void:
	brain.release_attack(context)
	_best_distance = context.flat_distance(creature().position)
	_since_gain = 0.0


func step(context: BrainContext) -> StringName:
	var away: Vector3 = creature().position - context.player_position
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.01 else Vector3.FORWARD
	var clip: StringName = &"burn" if creature().is_burning() else &"run"
	intent().go(creature().position + away * 8.0, creature().def.run_speed, clip)
	intent().look_at_point(creature().position + away)
	var pack: Pack = creature().pack
	var broken: bool = pack != null and pack.fleeing
	if broken:
		var distance: float = context.flat_distance(creature().position)
		if distance > _best_distance + CORNER_GAIN:
			_best_distance = distance
			_since_gain = 0.0
		else:
			_since_gain += context.dt
		if _since_gain >= CORNER_SECONDS and distance < GONE_DISTANCE:
			brain.cornered = true
			return chase_state()
		var far: bool = distance >= GONE_DISTANCE
		if time >= GONE_SECONDS and far and not creature().fled:
			creature().fled = true
			context.events.append(CreatureEvent.make(CreatureEvent.Kind.FLED, creature().id))
		return &""
	return chase_state() if not creature().is_burning() else &""
