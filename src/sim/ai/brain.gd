class_name Brain
extends RefCounted
## The state machine of one creature. States are small reusable classes; the creature's
## data picks which chase state it uses. Hits, stagger, nails, burning and a broken pack
## override the current state. Perception runs at 20 Hz, staggered by id; states run every
## tick.

const SENSE_EVERY_TICKS: int = 3
const OVERRIDABLE: Array[StringName] = [
	&"idle", &"alert", &"approach", &"circle", &"hover", &"keep_distance"
]

var creature: CreatureState
var perception: Perception = Perception.new()
var intent: Intent = Intent.new()
var detour: WardDetour
var state_name: StringName = &""
## A wolf of a broken pack that could not get away (a fence, a corner) turns and fights to
## the end instead of running on the spot forever.
var cornered: bool = false
## Direction locked at the end of the wind-up, used by the attack.
var attack_direction: Vector3 = Vector3.FORWARD
## Seconds before a striga whose erasing was broken off may erase again.
var erase_cooldown: float = 0.0
## Where a perching creature leaps to next.
var leap_target: Vector3 = Vector3.ZERO
## Seconds since the brain started, and when each attack with a cooldown may come again.
var age: float = 0.0
var ready_at: Dictionary[StringName, float] = {}

var _states: Dictionary[StringName, BrainState] = {}
var _state: BrainState
var _tick: int = 0
var _calls_heard: int = 0


func _init(subject: CreatureState) -> void:
	creature = subject
	detour = WardDetour.new(subject.id)
	_tick = subject.id % SENSE_EVERY_TICKS
	_add(&"idle", IdleState.new())
	_add(&"alert", AlertState.new())
	_add(&"approach", ApproachState.new())
	_add(&"circle", CircleState.new())
	_add(&"windup", WindupState.new())
	_add(&"attack", AttackState.new())
	_add(&"recover", RecoverState.new())
	_add(&"stagger", StaggerState.new())
	_add(&"hurt", HurtState.new())
	_add(&"flee", FleeState.new())
	_add(&"dead", DeadState.new())
	_add(&"pinned", PinnedState.new())
	_add(&"call", CallState.new())
	BrainSpecials.add_states(self)


func start(context: BrainContext, first: StringName = &"idle") -> void:
	_switch(BrainSpecials.first_state(creature.def) if first == &"idle" else first, context)


func step(context: BrainContext, query: WorldQuery, player_eye: Vector3) -> void:
	_tick += 1
	age += context.dt
	erase_cooldown = maxf(erase_cooldown - context.dt, 0.0)
	_answer_call(context)
	if _tick % SENSE_EVERY_TICKS == 0 and creature.is_alive():
		var sense_dt: float = context.dt * float(SENSE_EVERY_TICKS)
		perception.sense(creature, player_eye, query, sense_dt)
	var forced: StringName = _override()
	if forced != &"" and forced != state_name:
		_switch(forced, context)
	_state.time += context.dt
	var next: StringName = _state.step(context)
	if next != &"" and next != state_name:
		_switch(next, context)
	detour.apply(intent, creature, context.wards, query, context.dt)


## Where to chase: the player while the creature still has a lead, else the last place.
func chase_goal(context: BrainContext) -> Vector3:
	if perception.remembers(creature.def.memory_seconds):
		return context.player_position
	return perception.last_known


func aim_attack(target: Vector3) -> void:
	var offset: Vector3 = target - creature.position
	offset.y = 0.0
	attack_direction = offset.normalized() if offset.length_squared() > 0.0001 else creature.facing


func release_attack(context: BrainContext) -> void:
	context.tokens.release(creature.id)
	if creature.pack != null:
		creature.pack.end_lunge(creature.id)


## Adds or replaces a state (a creature's specials, BrainSpecials).
func add_state(state_key: StringName, state: BrainState) -> void:
	_add(state_key, state)


## True when the attack's cooldown is over.
func is_ready(attack_id: StringName) -> bool:
	return age >= ready_at.get(attack_id, 0.0)


## Starts the attack's cooldown.
func cool_down(attack: AttackDef) -> void:
	ready_at[attack.id] = age + attack.cooldown_seconds


## A pack member hears its leader's howl: it knows where the player is again.
func _answer_call(context: BrainContext) -> void:
	var pack: Pack = creature.pack
	if pack == null or pack.calls <= _calls_heard:
		return
	_calls_heard = pack.calls
	if creature != pack.leader and creature.is_alive():
		perception.alert_at(context.player_position)


func _override() -> StringName:
	if not creature.is_alive():
		return &"dead"
	if creature.pack != null and creature.pack.fleeing and not cornered:
		return &"flee"
	if creature.is_pinned():
		return &"pinned"
	if creature.stagger_left > 0.0 and state_name != &"stagger":
		return &"stagger"
	if creature.is_burning() and creature.def.flees_when_burning:
		return &"flee"
	if creature.hit_left > 0.0 and OVERRIDABLE.has(state_name):
		return &"hurt"
	return &""


func _add(state_key: StringName, state: BrainState) -> void:
	state.brain = self
	_states[state_key] = state


func _switch(state_key: StringName, context: BrainContext) -> void:
	if _state != null:
		_state.exit(context)
	state_name = state_key
	_state = _states[state_key]
	_state.time = 0.0
	_state.enter(context)
