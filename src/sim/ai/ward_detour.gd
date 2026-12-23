class_name WardDetour
extends RefCounted
## Creatures fear wards (docs/gdd.md "Wards" rule 4): a walker whose path to its goal runs
## over a live floor ward goes another way, through a waypoint beside the ward or through
## another open doorway or gate, when that way is at most DETOUR_LIMIT times as long as the
## way straight over; otherwise it walks through. So a ward in a choke point is a real
## choice for both sides. One per brain; it looks again every RECHECK_SECONDS or when the
## goal moves, since path queries cost.

const DETOUR_LIMIT: float = 1.5
const RECHECK_SECONDS: float = 0.5
## After a look that found a ward on the way but no way round, the next look waits longer:
## the answer rarely changes, and each look costs path queries.
const NO_WAY_RECHECK_SECONDS: float = 2.0
const GOAL_MOVED: float = 2.0
const REACHED: float = 1.0
## Distance kept from the ward's edge, besides the creature's own radius.
const CLEARANCE: float = 0.6
## Points tested round a ward.
const DIRECTIONS: int = 8
## Path samples per metre when checking whether a path touches a ward.
const SAMPLES_PER_METRE: float = 4.0
## A detour that gains less than STALL_GAIN metres on its waypoint in STALL_SECONDS (a body
## held by a corner, a crowd or a waypoint the body cannot quite reach) is given up, and the
## creature walks straight on for BRAVE_SECONDS: fear of a ward never freezes a fight.
const STALL_SECONDS: float = 2.0
const STALL_GAIN: float = 0.5
const BRAVE_SECONDS: float = 4.0

var waypoint: Vector3 = Vector3.ZERO
var active: bool = false
## True when the last look found a ward on the way (with or without a way round).
var last_crossed: bool = false

var _recheck_left: float = 0.0
var _goal: Vector3 = Vector3.INF
var _brave_left: float = 0.0
var _stall_time: float = 0.0
var _stall_best: float = INF


## Spreads the looks of many creatures over the ticks instead of all on one.
func _init(creature_id: int = 0) -> void:
	_recheck_left = RECHECK_SECONDS * float(creature_id % 30) / 30.0


## Bends a path intent of the creature round live floor wards (changes intent.target).
func apply(
	intent: Intent, creature: CreatureState, wards: Array[Ward], query: WorldQuery, dt: float
) -> void:
	if intent.move != Intent.Move.PATH or not creature.def.fears_wards:
		active = false
		return
	_recheck_left -= dt
	_brave_left -= dt
	if _brave_left > 0.0:
		active = false
		return
	if active and _flat(creature.position, waypoint) < REACHED:
		active = false
		_recheck_left = 0.0
	if active and _stalled(creature, dt):
		active = false
		_brave_left = BRAVE_SECONDS
		return
	var goal: Vector3 = intent.target
	if _recheck_left <= 0.0 or (_goal.is_finite() and _flat(goal, _goal) > GOAL_MOVED):
		_recheck_left = RECHECK_SECONDS
		_goal = goal
		var near: Array[Ward] = near_wards(creature.position, goal, wards, creature.def.radius)
		last_crossed = false
		var around: Variant = null
		if not near.is_empty():
			var path: PackedVector3Array = query.path(creature.position, goal)
			last_crossed = first_touched(path, near, creature.def.radius) != null
			if last_crossed:
				around = route(creature.position, goal, near, query, creature.def.radius)
		var was: Vector3 = waypoint
		if around == null and last_crossed:
			_recheck_left = NO_WAY_RECHECK_SECONDS
		active = around is Vector3
		if active:
			waypoint = around
			if _flat(was, waypoint) > REACHED:
				_stall_time = 0.0
				_stall_best = INF
	if active:
		intent.target = waypoint


## True once the creature has been on the way to the same waypoint for STALL_SECONDS
## without getting STALL_GAIN closer.
func _stalled(creature: CreatureState, dt: float) -> bool:
	var left: float = _flat(creature.position, waypoint)
	if left < _stall_best - STALL_GAIN:
		_stall_best = left
		_stall_time = 0.0
		return false
	_stall_time += dt
	if _stall_time < STALL_SECONDS:
		return false
	_stall_time = 0.0
	_stall_best = INF
	return true


## The waypoint to walk round the first ward on the way, or null to go straight on (no
## ward on the path, no way round, or every way round longer than DETOUR_LIMIT times).
static func route(
	from: Vector3, goal: Vector3, wards: Array[Ward], query: WorldQuery, body: float
) -> Variant:
	var floor_wards: Array[Ward] = _floor_wards(wards)
	if floor_wards.is_empty():
		return null
	var path: PackedVector3Array = query.path(from, goal)
	var crossed: Ward = first_touched(path, floor_wards, body)
	if crossed == null or crossed.touches(from, body) or crossed.touches(goal, body):
		return null
	var straight: float = length(path)
	var best: Variant = null
	var best_length: float = straight * DETOUR_LIMIT
	var sides: Array[Vector3] = []
	sides.assign(Array(_candidates(from, goal, crossed, query, body, best_length)))
	sides.sort_custom(
		func(a: Vector3, b: Vector3) -> bool:
			return _flat(from, a) + _flat(a, goal) < _flat(from, b) + _flat(b, goal)
	)
	for side: Vector3 in sides:
		# A path is never shorter than the straight line, so once the straight way through a
		# point is longer than the best way found, no later point can win (sorted).
		if _flat(from, side) + _flat(side, goal) > best_length:
			break
		var there: PackedVector3Array = query.path(from, side)
		if there.is_empty() or _flat(there[there.size() - 1], side) > 0.5:
			continue
		var on: PackedVector3Array = query.path(side, goal)
		var total: float = length(there) + length(on)
		if total > best_length:
			continue
		if first_touched(there, floor_wards, body) != null:
			continue
		if first_touched(on, floor_wards, body) != null:
			continue
		best = side
		best_length = total
	return best


## The live floor wards that could matter on the way from `from` to `goal`: those inside
## the ellipse a detour of DETOUR_LIMIT may reach (plus the ward's size), so a creature far
## from every ward spends no path query on them.
static func near_wards(
	from: Vector3, goal: Vector3, wards: Array[Ward], body: float
) -> Array[Ward]:
	var found: Array[Ward] = []
	var limit: float = _flat(from, goal) * DETOUR_LIMIT
	for ward: Ward in _floor_wards(wards):
		var reach: float = 2.0 * (ward.radius() + body + CLEARANCE)
		if _flat(from, ward.position) + _flat(ward.position, goal) <= limit + reach:
			found.append(ward)
	return found


## Points beside the ward and the open passages that could lie on a short enough way.
static func _candidates(
	from: Vector3, goal: Vector3, ward: Ward, query: WorldQuery, body: float, limit: float
) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	var reach: float = ward.radius() + body + CLEARANCE
	for index: int in DIRECTIONS:
		var angle: float = TAU * float(index) / float(DIRECTIONS)
		var side: Vector3 = ward.position + Vector3(cos(angle), 0.0, sin(angle)) * reach
		side.y = from.y
		points.append(side)
	for passage: Vector3 in query.passages():
		if ward.touches(passage, body):
			continue
		if _flat(from, passage) + _flat(passage, goal) <= limit:
			points.append(Vector3(passage.x, from.y, passage.z))
	return points


## The first ward that a body of the given radius touches when it follows the path.
static func first_touched(path: PackedVector3Array, wards: Array[Ward], body: float) -> Ward:
	for index: int in range(1, path.size()):
		var a: Vector3 = path[index - 1]
		var b: Vector3 = path[index]
		var samples: int = maxi(ceili(a.distance_to(b) * SAMPLES_PER_METRE), 1)
		for step: int in samples + 1:
			var point: Vector3 = a.lerp(b, float(step) / float(samples))
			for ward: Ward in wards:
				if ward.touches(point, body):
					return ward
	return null


static func length(path: PackedVector3Array) -> float:
	var total: float = 0.0
	for index: int in range(1, path.size()):
		total += path[index - 1].distance_to(path[index])
	return total


static func _floor_wards(wards: Array[Ward]) -> Array[Ward]:
	var found: Array[Ward] = []
	for ward: Ward in wards:
		if ward.acts() and ward.surface == Ward.Surface.FLOOR:
			found.append(ward)
	return found


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
