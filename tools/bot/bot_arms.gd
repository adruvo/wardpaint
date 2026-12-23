class_name BotArms
extends RefCounted
## How the bot picks and points its weapons, and how it keeps off walls while walking: the
## choices a player makes without thinking. Shotgun up close, the salt sling into a crowd,
## the bear rifle at a big or far target, the nail crank at middle range, the pepperbox
## when the rest is empty, the axe last. The vodník's soul pots before his body.

## Two body widths: closer than this to a wall the bot eases away from it.
const WALL_CLEARANCE: float = 1.1
const FEELERS: Array[float] = [-70.0, -35.0, 35.0, 70.0]


## The weapon for a target at a distance with a crowd around it. A route can ask for one
## weapon (`prefer`, the proving yard shows each weapon on the fight made for it); it is
## used while it has ammunition, except the sling up close, which would splash the bot.
static func best_weapon(
	player: PlayerState, distance: float, crowd: int, prefer: WeaponDef = null
) -> StringName:
	var has: Callable = func(weapon: StringName, ammo: StringName, need: int) -> bool:
		return player.weapons.has(weapon) and player.ammo_of(ammo) >= need
	if prefer != null and has.call(prefer.id, prefer.ammo_type, prefer.ammo_per_shot):
		if prefer.fire_kind != WeaponDef.FireKind.LOB or distance > 6.0:
			return prefer.id
	if distance < 7.0 and has.call(&"shotgun", &"shells", 1):
		return &"shotgun"
	if crowd >= 3 and distance > 6.0 and distance < 26.0 and has.call(&"sling", &"salt_pots", 1):
		return &"sling"
	if distance > 16.0 and has.call(&"rifle", &"bullets", 5):
		return &"rifle"
	if distance < 35.0 and has.call(&"nail_crank", &"nails", 1):
		return &"nail_crank"
	if has.call(&"revolver", &"bullets", 1):
		return &"revolver"
	if has.call(&"shotgun", &"shells", 1):
		return &"shotgun"
	return &"axe"


## Where to point so the shot lands on the core: straight at it, or for a lob above it by
## the drop of the flight, less the lift the launch pitch already gives.
static func aim_point(def: WeaponDef, core: Vector3, eye: Vector3) -> Vector3:
	if def == null or def.fire_kind != WeaponDef.FireKind.LOB or def.projectile == null:
		return core
	var flat: float = Vector2(core.x - eye.x, core.z - eye.z).length()
	var flight: float = flat / maxf(def.projectile.speed, 1.0)
	var drop: float = 0.5 * def.projectile.gravity * flight * flight
	var lift: float = tan(deg_to_rad(def.launch_pitch_degrees)) * flat
	return core + Vector3.UP * maxf(drop - lift, 0.0)


## Where to shoot a creature: a closed soul pot on the side facing the eye when it has
## them (the vodník's belt, x2 and a stagger each), else its core.
static func target_point(creature: CreatureState, eye: Vector3) -> Vector3:
	var toward: Vector3 = Vector3(eye.x - creature.position.x, 0.0, eye.z - creature.position.z)
	var best: Vector3 = creature.core()
	var best_facing: float = 0.0
	for index: int in creature.pots_closed.size():
		if not creature.pots_closed[index]:
			continue
		var pot: Vector3 = creature.local_point(creature.def.pot_offsets[index])
		var out: Vector3 = Vector3(pot.x - creature.position.x, 0.0, pot.z - creature.position.z)
		var facing: float = out.normalized().dot(toward.normalized())
		if facing > best_facing:
			best = pot
			best_facing = facing
	return best


## Living creatures within radius of a point (the sling's crowd).
static func crowd_at(roster: CreatureRoster, point: Vector3, radius: float) -> int:
	var count: int = 0
	for creature: CreatureState in roster.creatures:
		if (
			creature.is_alive()
			and not creature.fled
			and creature.position.distance_to(point) < radius
		):
			count += 1
	return count


## The walking direction eased away from walls close to the sides, so the bot keeps to the
## middle of a lane instead of rubbing along fences and houses as a navigation path does.
static func clearance(query: WorldQuery, me: Vector3, direction: Vector3) -> Vector3:
	if query == null or direction.length_squared() < 0.01:
		return direction
	var waist: Vector3 = me + Vector3.UP * 0.9
	var push: Vector3 = Vector3.ZERO
	for degrees: float in FEELERS:
		var feeler: Vector3 = direction.rotated(Vector3.UP, deg_to_rad(degrees))
		var hit: HitInfo = query.ray(waist, waist + feeler * WALL_CLEARANCE, WorldQuery.WORLD_MASK)
		if hit != null:
			var near: float = 1.0 - waist.distance_to(hit.point) / WALL_CLEARANCE
			push -= feeler * near
	var eased: Vector3 = direction + Vector3(push.x, 0.0, push.z) * 0.8
	return eased.normalized() if eased.length_squared() > 0.01 else direction


## The flat direction of the first corner of the navigation path to a point, so the bot
## walks around fences and houses instead of into them (to the nearest reachable place when
## the point is off the mesh). A path that starts away from the bot (it stands off the mesh,
## the nearest mesh is behind a wall) is no help: then it heads straight there.
static func toward(runner: LevelRunner, point: Vector3) -> Vector3:
	var me: Vector3 = runner.player.global_position
	var map: RID = runner.get_world_3d().navigation_map
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map, me, point, true)
	var corner: Vector3 = point
	if not path.is_empty() and _flat(path[0] - me).length() < 1.0:
		for step: Vector3 in path:
			if _flat(step - me).length() > 0.6:
				corner = step
				break
	return _flat(corner - me).normalized()


## The nearest creature the bot can see within sight and is not leaving alone (ignored:
## creature id to the time until which it is left alone), or null.
static func pick_target(
	runner: LevelRunner, sight: float, ignored: Dictionary[int, float], now: float
) -> CreatureState:
	var best: CreatureState = null
	var best_distance: float = sight
	var eye: Vector3 = runner.player.eye()
	for creature: CreatureState in runner.session.roster.creatures:
		if not creature.targetable() or ignored.get(creature.id, -1.0) > now:
			continue
		var distance: float = eye.distance_to(creature.core())
		if distance < best_distance and runner.loop.query.line_of_sight(eye, creature.core()):
			best = creature
			best_distance = distance
	return best


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
