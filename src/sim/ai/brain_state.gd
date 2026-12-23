class_name BrainState
extends RefCounted
## One reusable state of a creature brain. step() returns the name of the next state, or
## an empty name to stay.

## The brain this state belongs to. Held weakly: the brain owns its states, and a strong
## reference back would keep both alive forever (RefCounted has no cycle collector).
var brain: Brain:
	get:
		if _brain == null:
			return null
		var held: Object = _brain.get_ref()
		return held as Brain
	set(value):
		_brain = null if value == null else weakref(value)
## Seconds spent in this state.
var time: float = 0.0

var _brain: WeakRef = null


func enter(_context: BrainContext) -> void:
	pass


func step(_context: BrainContext) -> StringName:
	return &""


func exit(_context: BrainContext) -> void:
	pass


func creature() -> CreatureState:
	return brain.creature


func intent() -> Intent:
	return brain.intent


## Name of the state that chases the player for this kind of creature.
func chase_state() -> StringName:
	if BrainSpecials.CHASE.has(creature().def.brain):
		return BrainSpecials.CHASE[creature().def.brain]
	if creature().def.brain == CreatureDef.BrainKind.PACK_HUNTER:
		return &"circle"
	return &"approach"


## Asks for a ranged wind-up: the attack is ready, the player is seen and in range, and an
## attack token is free.
func may_shoot(context: BrainContext) -> bool:
	var attack: AttackDef = creature().def.first_attack()
	if attack == null or not brain.is_ready(attack.id) or not context.player_alive:
		return false
	if not brain.perception.sees:
		return false
	if creature().position.distance_to(context.player_position) > attack.start_range:
		return false
	return context.tokens.take(creature().id)
