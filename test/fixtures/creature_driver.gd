class_name CreatureDriver
extends RefCounted
## Moves creatures by their brains' intents on flat ground, without physics, so brain
## tests can run thousands of ticks in milliseconds. Flyers and leaps move in 3D, nailed
## creatures go to their pin, perched ones hold still.

const DT: float = 1.0 / 60.0

var roster: CreatureRoster
## The level's wards and flight list the brains are given (CreatureRoster.attach).
var wards: WardField = WardField.new(ContentLibrary.wards())
var projectiles: ProjectileSystem = ProjectileSystem.new()
var query: GridWorldQuery = GridWorldQuery.new()
var player: Vector3 = Vector3.ZERO
var player_alive: bool = true
var events: Array[CreatureEvent] = []
var damage_taken: float = 0.0
## Highest number of creatures holding an attack token at the same time.
var most_attackers: int = 0
var most_lungers: int = 0


func _init(seed_value: int = 1) -> void:
	roster = CreatureRoster.new(ContentLibrary.creatures(), SimRng.new(seed_value))
	roster.attach(projectiles, wards)


func run(seconds: float) -> void:
	for index: int in roundi(seconds / DT):
		tick()


func tick() -> void:
	var context: BrainContext = roster.step(
		DT, player, player + Vector3.UP * 1.6, player_alive, query
	)
	events.append_array(context.events)
	damage_taken += context.player_damage
	most_attackers = maxi(most_attackers, roster.tokens.count())
	var lunging: int = 0
	for creature: CreatureState in roster.creatures:
		var brain: Brain = roster.brain_of(creature.id)
		if (
			brain.state_name == &"attack"
			and creature.def.brain == CreatureDef.BrainKind.PACK_HUNTER
		):
			lunging += 1
		_move(creature, brain.intent)
	most_lungers = maxi(most_lungers, lunging)


func count(kind: CreatureEvent.Kind) -> int:
	return events.filter(func(event: CreatureEvent) -> bool: return event.kind == kind).size()


func state_of(creature: CreatureState) -> StringName:
	return roster.brain_of(creature.id).state_name


func _move(creature: CreatureState, intent: Intent) -> void:
	if not creature.is_alive():
		return
	if creature.is_pinned():
		creature.position = creature.pin_point
		return
	var airborne: bool = creature.def.flies() or intent.move == Intent.Move.LEAP
	var clinging: bool = creature.perched and intent.move != Intent.Move.LEAP
	if intent.move != Intent.Move.STAND and not clinging:
		var offset: Vector3 = intent.target - creature.position
		if not airborne:
			offset.y = 0.0
		var step: float = minf(intent.speed * DT, offset.length())
		if offset.length_squared() > 0.0001:
			creature.position += offset.normalized() * step
			var flat: Vector3 = Vector3(offset.x, 0.0, offset.z)
			if flat.length_squared() > 0.0001:
				creature.facing = flat.normalized()
	creature.position += creature.push * DT
	creature.push = creature.push.move_toward(Vector3.ZERO, 30.0 * DT)
	if intent.has_face:
		var look: Vector3 = intent.face - creature.position
		look.y = 0.0
		if look.length_squared() > 0.0001:
			creature.facing = look.normalized()
