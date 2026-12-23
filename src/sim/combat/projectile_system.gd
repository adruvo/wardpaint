class_name ProjectileSystem
extends RefCounted
## Everything in flight, stepped at the fixed rate: gravity, bounces, hits on creatures,
## the player and the world (docs/architecture.md, "Projectiles"). Creature bodies and the
## player are columns the rules know; walls come from the WorldQuery. Damage is applied by
## the caller from the events (ProjectileRules), so this class only moves and touches.

const MAX_LIVE: int = 200
const PLAYER_RADIUS: float = 0.35
const PLAYER_HEIGHT: float = 1.8
## Height above the player's feet a homing shot turns toward.
const HOMING_HEIGHT: float = 1.2

var shots: Array[Projectile] = []
## Speed of creature projectiles (difficulty); player projectiles never change.
var creature_speed_factor: float = 1.0

var _next_id: int = 1


## Starts a projectile. The oldest one is dropped when the budget is full.
func launch(
	def: ProjectileDef,
	from: Vector3,
	direction: Vector3,
	thrower: Projectile.Thrower,
	damage: float
) -> Projectile:
	if shots.size() >= MAX_LIVE:
		shots.pop_front()
	var shot: Projectile = Projectile.new()
	shot.id = _next_id
	_next_id += 1
	shot.def = def
	shot.thrower = thrower
	shot.damage = damage
	shot.position = from
	shot.velocity = direction.normalized() * def.speed
	shot.bounces_left = def.bounces
	shots.append(shot)
	return shot


## Moves every projectile one tick. Knot wards slow creature projectiles crossing them
## (gdd "Wards"); the player's own pass through unchanged.
func step(
	dt: float,
	creatures: Array[CreatureState],
	player_position: Vector3,
	query: WorldQuery,
	wards: WardField
) -> Array[ProjectileEvent]:
	var events: Array[ProjectileEvent] = []
	for shot: Projectile in shots:
		_advance(shot, dt, creatures, player_position, query, wards, events)
	shots = shots.filter(func(shot: Projectile) -> bool: return shot.alive)
	return events


func clear() -> void:
	shots.clear()


func _advance(
	shot: Projectile,
	dt: float,
	creatures: Array[CreatureState],
	player_position: Vector3,
	query: WorldQuery,
	wards: WardField,
	events: Array[ProjectileEvent]
) -> void:
	shot.age += dt
	if shot.age >= shot.def.lifetime:
		_end(
			shot,
			(
				ProjectileEvent.Kind.BURST
				if shot.def.bursts_on_expiry
				else ProjectileEvent.Kind.EXPIRED
			),
			shot.position,
			events
		)
		return
	var scale: float = 1.0
	if shot.thrower == Projectile.Thrower.CREATURE:
		scale = creature_speed_factor * wards.projectile_factor_at(shot.position)
		if shot.def.homing_degrees > 0.0:
			_home(shot, player_position + Vector3.UP * HOMING_HEIGHT, dt * scale)
	shot.velocity.y -= shot.def.gravity * dt * scale
	var from: Vector3 = shot.position
	var to: Vector3 = from + shot.velocity * dt * scale
	var reach: float = shot.def.radius
	var best: float = 2.0
	var target: int = -1
	if shot.thrower == Projectile.Thrower.PLAYER:
		for creature: CreatureState in creatures:
			if not creature.is_alive() or creature.fled:
				continue
			var t: float = column_hit(
				from, to, creature.position, creature.def.radius + reach, creature.def.height
			)
			if t >= 0.0 and t < best:
				best = t
				target = creature.id
	else:
		var t_player: float = column_hit(
			from, to, player_position, PLAYER_RADIUS + reach, PLAYER_HEIGHT
		)
		if t_player >= 0.0:
			best = t_player
	var wall: HitInfo = query.ray(from, to, WorldQuery.WORLD_MASK)
	var wall_t: float = 2.0
	if wall != null:
		wall_t = from.distance_to(wall.point) / maxf(from.distance_to(to), 0.0001)
	if best <= 1.0 and best <= wall_t:
		var point: Vector3 = from.lerp(to, best)
		var kind: ProjectileEvent.Kind = ProjectileEvent.Kind.HIT_PLAYER
		if target >= 0:
			kind = (
				ProjectileEvent.Kind.BURST
				if shot.def.splashes()
				else ProjectileEvent.Kind.HIT_CREATURE
			)
		var hit: ProjectileEvent = _end(shot, kind, point, events)
		hit.creature_id = target
		hit.normal = -shot.velocity.normalized()
		return
	if wall != null:
		_touch_wall(shot, wall, events)
		return
	shot.position = to


## Turns a homing shot toward the target by at most its turn rate, keeping its speed.
static func _home(shot: Projectile, target: Vector3, dt: float) -> void:
	var wanted: Vector3 = target - shot.position
	var speed: float = shot.velocity.length()
	if wanted.length_squared() < 0.0001 or speed < 0.0001:
		return
	var heading: Vector3 = shot.velocity / speed
	var angle: float = heading.angle_to(wanted.normalized())
	var most: float = deg_to_rad(shot.def.homing_degrees) * dt
	if angle <= most:
		shot.velocity = wanted.normalized() * speed
		return
	var axis: Vector3 = heading.cross(wanted.normalized())
	if axis.length_squared() < 0.000001:
		return
	shot.velocity = heading.rotated(axis.normalized(), most) * speed


func _touch_wall(shot: Projectile, wall: HitInfo, events: Array[ProjectileEvent]) -> void:
	if shot.bounces_left > 0:
		shot.bounces_left -= 1
		var normal: Vector3 = wall.normal.normalized()
		shot.velocity = (
			(shot.velocity - 2.0 * shot.velocity.dot(normal) * normal) * shot.def.bounce_keep
		)
		shot.position = wall.point + normal * (shot.def.radius + 0.01)
		var bounce: ProjectileEvent = ProjectileEvent.make(
			ProjectileEvent.Kind.BOUNCE, shot, wall.point
		)
		bounce.normal = normal
		bounce.matter = wall.matter
		events.append(bounce)
		return
	var kind: ProjectileEvent.Kind = (
		ProjectileEvent.Kind.BURST if shot.def.splashes() else ProjectileEvent.Kind.HIT_WORLD
	)
	var event: ProjectileEvent = _end(shot, kind, wall.point, events)
	event.normal = wall.normal
	event.matter = wall.matter


func _end(
	shot: Projectile, kind: ProjectileEvent.Kind, point: Vector3, events: Array[ProjectileEvent]
) -> ProjectileEvent:
	shot.alive = false
	shot.position = point
	var event: ProjectileEvent = ProjectileEvent.make(kind, shot, point)
	events.append(event)
	return event


## Where along the segment (0 to 1) it first enters a standing column (a creature or the
## player: a vertical cylinder from the feet up to the height), or -1 when it misses.
static func column_hit(
	from: Vector3, to: Vector3, feet: Vector3, radius: float, height: float
) -> float:
	var flat_from: Vector2 = Vector2(from.x - feet.x, from.z - feet.z)
	var flat_way: Vector2 = Vector2(to.x - from.x, to.z - from.z)
	var low: float = feet.y
	var high: float = feet.y + height
	if flat_from.length_squared() <= radius * radius:
		return (
			0.0 if from.y >= low and from.y <= high else _cap_hit(from, to, feet, radius, low, high)
		)
	var a: float = flat_way.length_squared()
	if a < 0.000001:
		return -1.0
	var b: float = 2.0 * flat_from.dot(flat_way)
	var c: float = flat_from.length_squared() - radius * radius
	var disc: float = b * b - 4.0 * a * c
	if disc < 0.0:
		return -1.0
	var t: float = (-b - sqrt(disc)) / (2.0 * a)
	if t < 0.0 or t > 1.0:
		return -1.0
	var y: float = lerpf(from.y, to.y, t)
	if y >= low and y <= high:
		return t
	return _cap_hit(from, to, feet, radius, low, high)


## Entry through the top or the bottom of the column.
static func _cap_hit(
	from: Vector3, to: Vector3, feet: Vector3, radius: float, low: float, high: float
) -> float:
	var rise: float = to.y - from.y
	if absf(rise) < 0.000001:
		return -1.0
	var best: float = -1.0
	for plane: float in [low, high]:
		var t: float = (plane - from.y) / rise
		if t < 0.0 or t > 1.0:
			continue
		var at: Vector3 = from.lerp(to, t)
		if Vector2(at.x - feet.x, at.z - feet.z).length() <= radius and (best < 0.0 or t < best):
			best = t
	return best
