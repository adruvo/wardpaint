class_name CombatResolver
extends RefCounted
## Turns weapon events into rays and hits: pellets fan out from the eye, a piercing round
## passes through creatures, the axe sweeps its arc, damage per creature is summed so a
## shotgun blast is one hit with one knockback. Returns what the view needs to show
## (impacts) and what the rules said.

const SHOT_MASK: int = WorldQuery.WORLD_MASK | WorldQuery.CREATURE_MASK

var impacts: Array[HitInfo] = []
var creature_events: Array[CreatureEvent] = []
## Creature ids killed by the last event at point blank (for the rare hit pause).
var point_blank_kill: bool = false
## Breakable things the axe struck this tick.
var smashed: Array[NodePath] = []


func resolve(
	event: WeaponEvent,
	session: Session,
	query: GodotWorldQuery,
	eye: Vector3,
	aim_basis: Basis,
	magnet: Callable,
	exclude: Array[RID]
) -> void:
	impacts.clear()
	creature_events.clear()
	smashed.clear()
	point_blank_kill = false
	match event.kind:
		WeaponEvent.Kind.SHOT:
			_shoot(event, session, query, eye, aim_basis, magnet, exclude)
		WeaponEvent.Kind.MELEE_HIT:
			_chop(event, session, query, eye, aim_basis, exclude)


func _shoot(
	event: WeaponEvent,
	session: Session,
	query: GodotWorldQuery,
	eye: Vector3,
	aim_basis: Basis,
	magnet: Callable,
	exclude: Array[RID]
) -> void:
	var def: WeaponDef = event.weapon
	var totals: Dictionary[int, float] = {}
	var directions: Dictionary[int, Vector3] = {}
	var pots: Dictionary[int, Array] = {}
	var nearest: float = 1000.0
	for offset: Vector2 in event.offsets:
		var bent: Vector3 = magnet.call(-aim_basis.z)
		var direction: Vector3 = spread_direction(bent, aim_basis.y, offset)
		var passed: Array[RID] = exclude.duplicate()
		for _through: int in def.pierce + 1:
			var hit: HitInfo = query.ray(eye, eye + direction * def.max_range, SHOT_MASK, passed)
			if hit == null:
				break
			impacts.append(hit)
			if not hit.hits_creature():
				break
			var creature: CreatureState = session.roster.by_id(hit.creature_id)
			hit.weak_point = creature != null and creature.is_weak_point(hit.point)
			if creature != null:
				DamageModel.mark_pot(hit, creature)
				if hit.pot >= 0:
					var struck_pots: Array = pots.get(hit.creature_id, [])
					struck_pots.append(hit.pot)
					pots[hit.creature_id] = struck_pots
			totals[hit.creature_id] = (
				totals.get(hit.creature_id, 0.0) + DamageModel.damage_of(def, event.damage, hit)
			)
			directions[hit.creature_id] = direction
			nearest = minf(nearest, hit.distance)
			passed.append(hit.rid)
	for creature_id: int in totals:
		_damage(creature_id, totals[creature_id], directions[creature_id], def, session, eye)
	for creature_id: int in pots:
		var struck: Array[int] = []
		struck.assign(pots[creature_id])
		creature_events.append_array(session.roster.open_pots(creature_id, struck))
	if nearest <= 3.0 and def.point_blank_pause:
		for result: CreatureEvent in creature_events:
			point_blank_kill = point_blank_kill or result.kind == CreatureEvent.Kind.DIED
	creature_events.append_array(session.roster.noise(eye, def.noise_radius))


## The aim bent by a pellet's offset in degrees (x yaw, y pitch).
static func spread_direction(aim: Vector3, up: Vector3, offset: Vector2) -> Vector3:
	var spread: Basis = Basis.looking_at(aim, up)
	spread = spread.rotated(spread.y, deg_to_rad(-offset.x)).rotated(spread.x, deg_to_rad(offset.y))
	return -spread.z


func _chop(
	event: WeaponEvent,
	session: Session,
	query: GodotWorldQuery,
	eye: Vector3,
	aim_basis: Basis,
	exclude: Array[RID]
) -> void:
	var def: WeaponDef = event.weapon
	var aim: Vector3 = -aim_basis.z
	var flat_aim: Vector3 = Vector3(aim.x, 0.0, aim.z).normalized()
	var best: CreatureState = null
	var best_distance: float = 1000.0
	for creature: CreatureState in session.roster.creatures:
		if not creature.targetable():
			continue
		var to_core: Vector3 = creature.core() - eye
		var reach: float = def.reach + creature.def.radius
		if to_core.length() > reach + creature.def.height * 0.5:
			continue
		var flat: Vector3 = Vector3(to_core.x, 0.0, to_core.z)
		var angle: float = rad_to_deg(flat_aim.angle_to(flat.normalized()))
		if flat.length() > 0.3 and angle > def.arc_degrees * 0.5:
			continue
		if not query.line_of_sight(eye, creature.core()):
			continue
		if flat.length() < best_distance:
			best_distance = flat.length()
			best = creature
	if best != null:
		var hit: HitInfo = HitInfo.new()
		hit.creature_id = best.id
		hit.point = best.core()
		hit.normal = -flat_aim
		hit.distance = best_distance
		hit.matter = best.def.matter
		impacts.append(hit)
		_damage(best.id, event.damage, flat_aim, def, session, eye)
	else:
		var wall: HitInfo = query.ray(eye, eye + aim * def.reach, WorldQuery.WORLD_MASK, exclude)
		if wall != null:
			impacts.append(wall)
			if not wall.collider_path.is_empty():
				smashed.append(wall.collider_path)
	creature_events.append_array(session.roster.noise(eye, def.noise_radius))


func _damage(
	creature_id: int,
	amount: float,
	direction: Vector3,
	def: WeaponDef,
	session: Session,
	eye: Vector3
) -> void:
	var creature: CreatureState = session.roster.by_id(creature_id)
	if creature == null:
		return
	var knockback: float = DamageModel.knockback_of(def, amount, creature.def)
	creature_events.append_array(session.roster.hit(creature_id, amount, direction, knockback, eye))
