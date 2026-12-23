class_name BrainHarness
extends RefCounted
## Steps single brains with a shared BrainContext, without a roster or bodies, so state
## tests can place creatures, set their status and check every tick. Creatures only move
## when a test moves them.

const DT: float = 1.0 / 60.0

var context: BrainContext = BrainContext.new()
var query: GridWorldQuery = GridWorldQuery.new()
var defs: Dictionary[StringName, CreatureDef] = {}

var _next_id: int = 1


func _init(seed_value: int = 1) -> void:
	for def: CreatureDef in ContentLibrary.creatures():
		defs[def.id] = def
	context.dt = DT
	context.tokens = AttackTokens.new(3)
	context.rng = SimRng.new(seed_value)
	context.ward_field = WardField.new(ContentLibrary.wards())
	context.projectiles = ProjectileSystem.new()


## A creature facing the player with a started brain; an alerted one knows where the
## player is and sees them.
func brain(kind: StringName, where: Vector3, alerted: bool = true, pack: Pack = null) -> Brain:
	var creature: CreatureState = CreatureState.new(defs[kind], _next_id, where)
	_next_id += 1
	var toward: Vector3 = context.player_position - where
	toward.y = 0.0
	creature.facing = toward.normalized() if toward.length_squared() > 0.0001 else Vector3.FORWARD
	if pack != null:
		pack.add(creature)
	var made: Brain = Brain.new(creature)
	made.start(context)
	if alerted:
		made.perception.alert_at(context.player_position)
		made.perception.sees = true
	return made


func eye() -> Vector3:
	return context.player_position + Vector3.UP * 1.6


func tick(subject: Brain, ticks: int = 1) -> void:
	for index: int in ticks:
		subject.creature.step_status(DT)
		subject.step(context, query, eye())
		if subject.creature.pack != null:
			subject.creature.pack.update(DT)


## Ticks until the brain is in the state. Returns the ticks it took, or -1 when it never got
## there within the limit.
func until(subject: Brain, state: StringName, max_ticks: int = 600) -> int:
	for index: int in max_ticks:
		if subject.state_name == state:
			return index
		tick(subject)
	return max_ticks if subject.state_name == state else -1


func count(kind: CreatureEvent.Kind) -> int:
	return (
		context.events.filter(func(event: CreatureEvent) -> bool: return event.kind == kind).size()
	)
