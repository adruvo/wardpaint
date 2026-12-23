class_name CreatureState
extends RefCounted
## Health and status of one creature: hits, stagger, burning, death. The brain decides
## what it does; the world layer reports where its body is.

var id: int = 0
var def: CreatureDef
## Level spawn marker id, so a checkpoint can remember which spawns are dead.
var spawn_id: StringName = &""
var health: float = 0.0
var position: Vector3 = Vector3.ZERO
var facing: Vector3 = Vector3.FORWARD
## The creature's pack, owned by the roster. Held weakly: the pack lists its members, and
## a strong reference back would keep both alive forever.
var pack: Pack:
	get:
		if _pack == null:
			return null
		var held: Object = _pack.get_ref()
		return held as Pack
	set(value):
		_pack = null if value == null else weakref(value)
var fled: bool = false
var burn_left: float = 0.0
var burn_dps: float = 0.0
var stagger_left: float = 0.0
var hit_left: float = 0.0
## Speed the world layer should add to the body this tick (knockback), then clear.
var push: Vector3 = Vector3.ZERO
## Share of its speed it may use this tick: below 1 inside a knot ward (set by WardEffects).
var slow: float = 1.0
## Share of damage it takes this tick: below 1 inside a bludička's shield (set by the
## roster).
var shield: float = 1.0
## Seconds it stays nailed to a wall, and where.
var pinned_left: float = 0.0
var pin_point: Vector3 = Vector3.ZERO
## True while it clings to a perch (a striga on a roof ridge): no gravity, no walking.
var perched: bool = false
## Still inside its keyhole (the mora before she comes out): nothing can see or hit it.
var inside: bool = false
## Where a climber is, reported by the world layer: on a wall, and the wall's normal.
var on_wall: bool = false
var wall_normal: Vector3 = Vector3.BACK
## Seconds its water stays out after salt (docs/gdd.md, the vodník: 5 s).
var doused_left: float = 0.0
## Soul pots still closed, by index (empty for creatures without pots).
var pots_closed: Array[bool] = []

var _pack: WeakRef = null


func _init(creature_def: CreatureDef, creature_id: int, where: Vector3) -> void:
	def = creature_def
	id = creature_id
	position = where
	health = def.health
	for index: int in def.pot_offsets.size():
		pots_closed.append(true)


func is_alive() -> bool:
	return health > 0.0


## Alive, in the fight and out in the open: what shots, wards and aim may touch.
func targetable() -> bool:
	return is_alive() and not fled and not inside


func is_burning() -> bool:
	return burn_left > 0.0 and is_alive()


func core() -> Vector3:
	return position + Vector3.UP * def.core_height


## True when a hit at the point lands on the weak point (docs/gdd.md, revolver x1.5).
func is_weak_point(point: Vector3) -> bool:
	if def.weak_point_radius <= 0.0:
		return false
	return local_point(def.weak_point_offset).distance_to(point) <= def.weak_point_radius


## A point in the creature's own frame (x right, y up, z ahead, from the feet) in the world.
func local_point(offset: Vector3) -> Vector3:
	var ahead: Vector3 = Vector3(facing.x, 0.0, facing.z).normalized()
	var side: Vector3 = ahead.cross(Vector3.UP)
	return position + side * offset.x + Vector3.UP * offset.y + ahead * offset.z


## The closed soul pot a hit at the point lands on, or -1.
func pot_at(point: Vector3) -> int:
	for index: int in pots_closed.size():
		var centre: Vector3 = local_point(def.pot_offsets[index])
		if pots_closed[index] and centre.distance_to(point) <= def.pot_radius:
			return index
	return -1


## Opens a closed pot: the soul flies out and the creature staggers (docs/gdd.md, the
## vodník: "each one shot open staggers him"). Returns the events.
func open_pot(index: int) -> Array[CreatureEvent]:
	var events: Array[CreatureEvent] = []
	if not is_alive() or index < 0 or index >= pots_closed.size() or not pots_closed[index]:
		return events
	pots_closed[index] = false
	stagger_left = def.stagger_seconds
	events.append(CreatureEvent.make(CreatureEvent.Kind.POT_OPENED, id, float(index)))
	events.append(CreatureEvent.make(CreatureEvent.Kind.STAGGERED, id))
	return events


## Salt on its water. True when it had water to put out (it was not doused already).
func douse() -> bool:
	if def.salt_seconds <= 0.0 or not is_alive():
		return false
	var fresh: bool = doused_left <= 0.0
	doused_left = def.salt_seconds
	return fresh


## Applies a hit. Returns the events it caused (hurt, staggered, died).
func take_hit(amount: float, direction: Vector3, knockback: float) -> Array[CreatureEvent]:
	var events: Array[CreatureEvent] = []
	if not is_alive() or amount <= 0.0:
		return events
	amount *= shield
	health = maxf(health - amount, 0.0)
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()
	push += flat * knockback
	var hurt: CreatureEvent = CreatureEvent.make(CreatureEvent.Kind.HURT, id, amount)
	hurt.direction = flat
	events.append(hurt)
	if not is_alive():
		events.append(CreatureEvent.make(CreatureEvent.Kind.DIED, id, amount))
		return events
	if amount >= def.stagger_threshold:
		stagger_left = def.stagger_seconds
		events.append(CreatureEvent.make(CreatureEvent.Kind.STAGGERED, id, amount))
	else:
		hit_left = maxf(hit_left, def.hit_react_seconds)
	return events


func is_pinned() -> bool:
	return pinned_left > 0.0 and is_alive()


## Nails the creature to a wall point for the seconds.
func pin(point: Vector3, seconds: float) -> void:
	if not is_alive():
		return
	pin_point = point
	pinned_left = maxf(pinned_left, seconds)


## Sets the creature on fire. Returns true when it was not burning before.
func ignite(seconds: float, damage_per_second: float) -> bool:
	if not is_alive():
		return false
	var fresh: bool = burn_left <= 0.0
	burn_left = maxf(burn_left, seconds)
	burn_dps = maxf(burn_dps, damage_per_second) if not fresh else damage_per_second
	return fresh


## Advances timers and the burn. Returns the events of this tick.
func step_status(dt: float) -> Array[CreatureEvent]:
	var events: Array[CreatureEvent] = []
	stagger_left = maxf(stagger_left - dt, 0.0)
	hit_left = maxf(hit_left - dt, 0.0)
	pinned_left = maxf(pinned_left - dt, 0.0)
	doused_left = maxf(doused_left - dt, 0.0)
	if burn_left <= 0.0 or not is_alive():
		return events
	var burn_time: float = minf(dt, burn_left)
	burn_left -= dt
	health = maxf(health - burn_dps * burn_time, 0.0)
	if not is_alive():
		events.append(CreatureEvent.make(CreatureEvent.Kind.DIED, id, burn_dps * burn_time))
	return events
