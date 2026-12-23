class_name CreatureRoster
extends RefCounted
## All creatures of the level with their brains, the attack tokens and the packs, and
## the bludičky's shield over their neighbours.

var defs: Dictionary[StringName, CreatureDef] = {}
var creatures: Array[CreatureState] = []
var tokens: AttackTokens = AttackTokens.new(3)
var rng: SimRng
## Multiplier of the damage the player takes (difficulty); 1 on Shepherd.
var damage_factor: float = 1.0
## The level's wards, which walkers path round (set by attach).
var ward_field: WardField
## Roof ridges and wall tops a perching creature may leap to (the level runner sets them).
var perches: Array[Vector3] = []

var _brains: Dictionary[int, Brain] = {}
var _packs: Dictionary[StringName, Pack] = {}
var _next_id: int = 1
var _context: BrainContext = BrainContext.new()


func _init(creature_defs: Array[CreatureDef], random: SimRng) -> void:
	for def: CreatureDef in creature_defs:
		defs[def.id] = def
	rng = random
	_context.tokens = tokens
	_context.rng = rng


func spawn(
	def_id: StringName,
	where: Vector3,
	facing: Vector3,
	spawn_id: StringName = &"",
	pack_key: StringName = &"",
	alerted: bool = false
) -> CreatureState:
	if not defs.has(def_id):
		push_error("Unknown creature %s" % def_id)
		return null
	var def: CreatureDef = defs[def_id]
	if def.flies():
		where += Vector3.UP * (def.hover_min + def.hover_max) * 0.5
	var creature: CreatureState = CreatureState.new(def, _next_id, where)
	_next_id += 1
	creature.spawn_id = spawn_id
	creature.facing = Vector3(facing.x, 0.0, facing.z).normalized()
	if creature.facing.length_squared() < 0.5:
		creature.facing = Vector3.FORWARD
	if pack_key != &"":
		_pack(pack_key, creature.def).add(creature)
	creatures.append(creature)
	var brain: Brain = Brain.new(creature)
	_brains[creature.id] = brain
	_context.events = []
	brain.start(_context)
	if alerted:
		brain.perception.alert_at(where + creature.facing * 10.0)
	return creature


## Gives the brains the level's flight list (for what they throw) and its wards.
func attach(projectiles: ProjectileSystem, wards: WardField) -> void:
	_context.projectiles = projectiles
	_context.ward_field = wards
	ward_field = wards


func by_id(creature_id: int) -> CreatureState:
	for creature: CreatureState in creatures:
		if creature.id == creature_id:
			return creature
	return null


func brain_of(creature_id: int) -> Brain:
	return _brains.get(creature_id, null)


## Creatures still in the fight (alive and not fled).
func active_count() -> int:
	var count: int = 0
	for creature: CreatureState in creatures:
		if creature.is_alive() and not creature.fled:
			count += 1
	return count


func step(
	dt: float, player_position: Vector3, player_eye: Vector3, alive: bool, query: WorldQuery
) -> BrainContext:
	_context.dt = dt
	_context.player_position = player_position
	_context.player_alive = alive
	_context.wards = ward_field.wards if ward_field != null else ([] as Array[Ward])
	_context.events = []
	_context.ward_events = []
	_context.player_damage = 0.0
	_context.launched = []
	_context.player_push = Vector3.ZERO
	_context.pinned_by = -1
	_context.perches = perches
	_shield()
	for creature: CreatureState in creatures:
		if creature.fled:
			continue
		_context.events.append_array(creature.step_status(dt))
		_brains[creature.id].step(_context, query, player_eye)
	for pack: Pack in _packs.values():
		pack.update(dt)
	_context.player_damage *= damage_factor
	return _context


## Applies a weapon hit; a hit always alerts the creature to the player.
func hit(
	creature_id: int, amount: float, direction: Vector3, knockback: float, player_at: Vector3
) -> Array[CreatureEvent]:
	var creature: CreatureState = by_id(creature_id)
	if creature == null:
		return []
	_brains[creature_id].perception.alert_at(player_at)
	return creature.take_hit(amount, direction, knockback)


## Opens the soul pots a hit landed on; every pot that opens staggers its carrier.
func open_pots(creature_id: int, pots: Array[int]) -> Array[CreatureEvent]:
	var events: Array[CreatureEvent] = []
	var creature: CreatureState = by_id(creature_id)
	if creature == null:
		return events
	for index: int in pots:
		events.append_array(creature.open_pot(index))
	return events


## Salt on a creature: its water goes out (DOUSED when it had water to lose).
func douse(creature_id: int) -> Array[CreatureEvent]:
	var creature: CreatureState = by_id(creature_id)
	if creature == null or not creature.douse():
		return []
	return [CreatureEvent.make(CreatureEvent.Kind.DOUSED, creature_id, creature.doused_left)]


## A loud sound (a shot) at the point. Returns ALERTED events of creatures it woke.
func noise(source: Vector3, radius: float) -> Array[CreatureEvent]:
	var events: Array[CreatureEvent] = []
	for creature: CreatureState in creatures:
		if not creature.is_alive():
			continue
		if _brains[creature.id].perception.hear(creature, source, radius):
			events.append(CreatureEvent.make(CreatureEvent.Kind.ALERTED, creature.id))
	return events


## Drops a creature whose body is gone (after its death or flight).
func forget(creature_id: int) -> void:
	var creature: CreatureState = by_id(creature_id)
	if creature == null:
		return
	tokens.release(creature_id)
	creatures.erase(creature)
	_brains.erase(creature_id)


func clear() -> void:
	creatures.clear()
	_brains.clear()
	_packs.clear()
	tokens.clear()


## Every creature within a living shield giver's radius (not the giver itself) takes only
## the giver's share of damage this tick.
func _shield() -> void:
	for creature: CreatureState in creatures:
		creature.shield = 1.0
	for giver: CreatureState in creatures:
		if giver.def.shield_radius <= 0.0 or not giver.is_alive() or giver.fled:
			continue
		for creature: CreatureState in creatures:
			if creature == giver or not creature.is_alive():
				continue
			if creature.position.distance_to(giver.position) <= giver.def.shield_radius:
				creature.shield = minf(creature.shield, giver.def.shield_factor)


func _pack(pack_key: StringName, def: CreatureDef) -> Pack:
	if not _packs.has(pack_key):
		var pack: Pack = Pack.new()
		pack.flee_below = def.flee_below
		_packs[pack_key] = pack
	return _packs[pack_key]
