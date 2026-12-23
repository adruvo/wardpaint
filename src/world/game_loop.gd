class_name GameLoop
extends Node
## Runs one level's rules at the fixed physics rate, in this order each tick: input, the
## player's capsule, weapons and their rays, the ward brush, wards on creatures, things in
## flight, creatures (brains, bodies), encounters, the player's own timers. Everything that
## happened is sent out as signals for the view (sounds, effects, HUD). No rules of its own.

signal weapon_fired(event: WeaponEvent, impacts: Array[HitInfo])
signal ward_happened(event: WardEvent)
signal projectile_happened(event: ProjectileEvent)
signal creature_happened(event: CreatureEvent)
signal player_hurt(amount: float, from: Vector3)
signal player_died
signal creature_spawned(body: CreatureBody)
## A shotgun kill at point blank: the one moment that may get a 40 ms hit pause.
signal point_blank_kill

const NOISE_OF_PAINT: float = 8.0

var session: Session
var sampler: InputSampler
var player: PlayerBody
var creatures_root: Node3D
var query: GodotWorldQuery
## False while paused, dead or finished: the world holds still.
var running: bool = true
## The input of the last tick.
var input: TickInput = TickInput.new()

var _resolver: CombatResolver = CombatResolver.new()
var _bodies: Dictionary[int, CreatureBody] = {}
var _models: Dictionary[StringName, PackedScene] = {}
## A creature held the player down last tick (the mora's pin).
var _pinned: bool = false


func setup(
	level_session: Session, body: PlayerBody, input_sampler: InputSampler, root: Node3D
) -> void:
	session = level_session
	player = body
	sampler = input_sampler
	creatures_root = root
	player.setup(session.motor.def)
	session.motor = player.motor
	sampler.friction = _friction


func _ready() -> void:
	process_physics_priority = -10


func _physics_process(dt: float) -> void:
	if not running or session == null:
		return
	if query == null:
		var world: World3D = player.get_world_3d()
		query = GodotWorldQuery.new(world.direct_space_state, world.navigation_map)
	sampler.carried = _carried_slots()
	sampler.take(input)
	if not session.player.is_alive():
		input = TickInput.new()
		input.yaw = sampler.yaw
		input.pitch = sampler.pitch
	var painting: float = 0.5 if session.wards.is_painting() else 1.0
	player.motor.speed_factor = painting * session.patches.factor_at(player.global_position)
	player.motor.held = _pinned and session.player.is_alive()
	player.advance(input, dt)
	_step_weapons(dt)
	_step_wards(dt)
	_step_projectiles(dt)
	_step_creatures(dt)
	session.player.step(dt)
	session.patches.step(dt)
	session.run.step(dt)


func body_of(creature_id: int) -> CreatureBody:
	return _bodies.get(creature_id, null)


func bodies() -> Array[CreatureBody]:
	var result: Array[CreatureBody] = []
	for body: CreatureBody in _bodies.values():
		result.append(body)
	return result


## Aim direction of the camera (yaw and pitch of the last tick).
func aim_basis() -> Basis:
	return Basis.from_euler(Vector3(input.pitch, input.yaw, 0.0))


## Removes every creature body and everything in flight (checkpoint and time trial
## restart).
func clear_creatures() -> void:
	for body: CreatureBody in _bodies.values():
		body.queue_free()
	_bodies.clear()
	_pinned = false
	session.roster.clear()
	session.projectiles.clear()
	session.patches.clear()


## A creature outside the encounters (tests and the level bench), with its body.
func spawn(
	def_id: StringName,
	where: Vector3,
	facing: Vector3,
	pack_key: StringName = &"",
	alerted: bool = false
) -> CreatureState:
	var creature: CreatureState = session.roster.spawn(
		def_id, where, facing, &"", pack_key, alerted
	)
	if creature != null:
		_spawn_body(creature)
	return creature


func _step_weapons(dt: float) -> void:
	if input.next_ward_pressed:
		session.wards.select_next(session.player)
	if input.ward_slot > 0:
		session.wards.select_slot(input.ward_slot, session.player)
	var events: Array[WeaponEvent] = session.weapons.step(input, session.player, session.rng, dt)
	for event: WeaponEvent in events:
		var impacts: Array[HitInfo] = []
		if event.kind == WeaponEvent.Kind.SHOT and event.weapon.is_projectile():
			_launch(event)
		elif event.kind == WeaponEvent.Kind.SHOT or event.kind == WeaponEvent.Kind.MELEE_HIT:
			_resolver.resolve(
				event, session, query, player.eye(), aim_basis(), _magnet, [player.get_rid()]
			)
			impacts = _resolver.impacts.duplicate()
			for creature_event: CreatureEvent in _resolver.creature_events:
				creature_happened.emit(creature_event)
			for path: NodePath in _resolver.smashed:
				var target: Node = get_node_or_null(path)
				if target != null and target.has_method(&"smash"):
					target.call(&"smash")
			if _resolver.point_blank_kill:
				point_blank_kill.emit()
		weapon_fired.emit(event, impacts)


## Nails and salt pots leave from the eye along the aim, bent by their spread and thrown a
## little upward; the view draws them from the muzzle.
func _launch(event: WeaponEvent) -> void:
	var def: WeaponDef = event.weapon
	var basis: Basis = aim_basis()
	var aim: Vector3 = (-basis.z).rotated(basis.x, deg_to_rad(def.launch_pitch_degrees))
	for offset: Vector2 in event.offsets:
		var direction: Vector3 = CombatResolver.spread_direction(aim, basis.y, offset)
		var shot: Projectile = session.projectiles.launch(
			def.projectile, player.eye(), direction, Projectile.Thrower.PLAYER, event.damage
		)
		shot.weapon = def
		projectile_happened.emit(
			ProjectileEvent.make(ProjectileEvent.Kind.LAUNCHED, shot, shot.position)
		)
	for alerted: CreatureEvent in session.roster.noise(player.eye(), def.noise_radius):
		creature_happened.emit(alerted)


func _step_projectiles(dt: float) -> void:
	var events: Array[ProjectileEvent] = session.projectiles.step(
		dt, session.roster.creatures, player.global_position, query, session.wards
	)
	for event: ProjectileEvent in events:
		for result: CreatureEvent in ProjectileRules.apply(
			event, session.roster, query, player.eye()
		):
			creature_happened.emit(result)
		_leave_patch(event)
		for washed: WardEvent in ProjectileRules.wash(event, session.wards):
			ward_happened.emit(washed)
		if event.kind == ProjectileEvent.Kind.HIT_PLAYER and session.player.is_alive():
			_knock_back(event.projectile)
			var lost: float = session.hurt_player(
				event.projectile.damage * session.roster.damage_factor
			)
			player_hurt.emit(lost, event.point - event.projectile.velocity.normalized())
			if not session.player.is_alive():
				player_died.emit()
		projectile_happened.emit(event)


## A creature's shot that lands on the world or the player leaves its slowing patch
## there (on the player's feet when it hit the player).
func _leave_patch(event: ProjectileEvent) -> void:
	var shot: Projectile = event.projectile
	if shot.thrower != Projectile.Thrower.CREATURE:
		return
	var at: Vector3 = event.point
	if event.kind == ProjectileEvent.Kind.HIT_PLAYER:
		at = player.global_position
	elif event.kind != ProjectileEvent.Kind.HIT_WORLD:
		return
	session.patches.leave(shot.def, at)


func _step_wards(dt: float) -> void:
	if input.ward_pressed and session.player.is_alive():
		var def: WardDef = session.wards.defs.get(session.wards.selected, null)
		var reach: float = (def.max_distance if def != null else 4.0) + 0.5
		var report: SurfaceReport = query.surface(player.eye(), -aim_basis().z, reach)
		var event: WardEvent = session.wards.paint(report, session.player)
		if event.kind == WardEvent.Kind.STARTED:
			session.weapons.blocked = def.paint_seconds
			session.roster.noise(player.eye(), NOISE_OF_PAINT)
		ward_happened.emit(event)
	for event: WardEvent in session.wards.step(dt):
		ward_happened.emit(event)
	for event: WardEvent in session.wards.affect(session.roster.creatures):
		ward_happened.emit(event)


func _step_creatures(dt: float) -> void:
	var alive: bool = session.player.is_alive()
	var made: Array[CreatureState] = session.director.step(dt, session.roster, player.eye(), query)
	for creature: CreatureState in made:
		_spawn_body(creature)
	var context: BrainContext = session.roster.step(
		dt, player.global_position, player.eye(), alive, query
	)
	for shot: Projectile in context.launched:
		projectile_happened.emit(
			ProjectileEvent.make(ProjectileEvent.Kind.LAUNCHED, shot, shot.position)
		)
	for event: CreatureEvent in context.events:
		creature_happened.emit(event)
	for event: WardEvent in context.ward_events:
		ward_happened.emit(event)
	_pinned = context.pinned_by >= 0
	if context.player_push.length_squared() > 0.0 and alive:
		player.motor.shove(context.player_push)
	if context.player_damage > 0.0 and alive:
		var lost: float = session.hurt_player(context.player_damage)
		player_hurt.emit(lost, context.player_damage_from)
		if not session.player.is_alive():
			player_died.emit()
	for body: CreatureBody in _bodies.values():
		body.advance(dt)
	_reap()


## A creature's throw that hits the player knocks them away from where it came.
func _knock_back(shot: Projectile) -> void:
	var def: ProjectileDef = shot.def
	var away: Vector3 = Vector3(shot.velocity.x, 0.0, shot.velocity.z).normalized()
	if def.push_speed > 0.0:
		player.motor.shove(away * def.push_speed + Vector3.UP * def.push_lift)


func _spawn_body(creature: CreatureState) -> void:
	var path: String = creature.def.scene
	if not _models.has(creature.def.id):
		var model: PackedScene = load(path)
		if model == null:
			push_error("Cannot load creature model %s" % path)
			return
		_models[creature.def.id] = model
	var body: CreatureBody = ClimbingBody.new() if creature.def.climbs_walls else CreatureBody.new()
	creatures_root.add_child(body)
	if body is ClimbingBody:
		var climber: ClimbingBody = body
		climber.player = player
	body.setup(creature, session.roster.brain_of(creature.id), _models[creature.def.id])
	_bodies[creature.id] = body
	creature_spawned.emit(body)


## Frees bodies whose death burst is over and creatures that fled out of sight.
func _reap() -> void:
	for creature_id: int in _bodies.keys():
		var body: CreatureBody = _bodies[creature_id]
		var gone: bool = body.view.death_done() or (body.state.fled and _out_of_view(body))
		if gone:
			_bodies.erase(creature_id)
			session.roster.forget(creature_id)
			body.queue_free()


func _out_of_view(body: CreatureBody) -> bool:
	return not query.line_of_sight(player.eye(), body.global_position + Vector3.UP)


## Aim assist friction for the stick: slower near a creature core in view.
func _carried_slots() -> Array[int]:
	var slots: Array[int] = []
	for weapon: StringName in session.player.weapons:
		if session.weapons.defs.has(weapon):
			slots.append(session.weapons.defs[weapon].slot)
	return slots


func _friction() -> float:
	if not sampler.pad_aiming():
		return 1.0
	return AimAssist.friction(player.eye(), _view_aim(), _visible_cores(), _assist())


## Bullet magnetism for hitscan pellets, pad only.
func _magnet(aim: Vector3) -> Vector3:
	if not sampler.pad_aiming():
		return aim
	return AimAssist.magnetised(player.eye(), aim, _visible_cores(), _assist())


## The setting, raised to the difficulty's floor (Pilgrim: full) unless it is off.
func _assist() -> AimAssist.Strength:
	var chosen: int = Settings.data.aim_assist
	if chosen == 0:
		return AimAssist.Strength.OFF
	return maxi(chosen, session.difficulty.aim_assist_floor) as AimAssist.Strength


func _view_aim() -> Vector3:
	return -Basis.from_euler(Vector3(sampler.pitch, sampler.yaw, 0.0)).z


func _visible_cores() -> PackedVector3Array:
	var cores: PackedVector3Array = PackedVector3Array()
	if query == null:
		return cores
	for creature: CreatureState in session.roster.creatures:
		if not creature.targetable():
			continue
		var near: bool = creature.position.distance_to(player.global_position) < 40.0
		if near and query.line_of_sight(player.eye(), creature.core()):
			cores.append(creature.core())
	return cores
