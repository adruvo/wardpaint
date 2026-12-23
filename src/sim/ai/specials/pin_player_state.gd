class_name PinPlayerState
extends BrainState
## The nightmare on the sleeper's chest: the mora holds the player down (they can neither
## walk nor jump) and hurts them every second (docs/gdd.md: 12/s) until any attack hits
## her; then she is thrown off and flinches.

## How far in front of the player she clings, and how fast she is thrown off, m and m/s.
const CLING: float = 0.75
const THROWN_SPEED: float = 7.0

var _side: Vector3 = Vector3.FORWARD


func enter(context: BrainContext) -> void:
	var offset: Vector3 = creature().position - context.player_position
	offset.y = 0.0
	_side = offset.normalized() if offset.length_squared() > 0.0001 else -creature().facing
	intent().stand(&"pin")
	context.events.append(CreatureEvent.make(CreatureEvent.Kind.PINNED, creature().id))


func step(context: BrainContext) -> StringName:
	if not context.player_alive:
		return chase_state()
	if creature().hit_left > 0.0:
		return &"hurt"
	var attack: AttackDef = creature().def.first_attack()
	context.pinned_by = creature().id
	context.player_damage += attack.hold_dps * context.dt
	context.player_damage_from = creature().position
	intent().go(context.player_position + _side * CLING, attack.lunge_speed, &"pin", true)
	intent().look_at_point(context.player_position)
	return &""


func exit(context: BrainContext) -> void:
	brain.release_attack(context)
	creature().push = _side * THROWN_SPEED
	context.events.append(CreatureEvent.make(CreatureEvent.Kind.PIN_BROKEN, creature().id))
