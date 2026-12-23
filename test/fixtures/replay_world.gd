class_name ReplayWorld
extends RefCounted
## The rules of a run stepped without the engine's physics, for input recordings: the
## player's motor on flat ground, weapons (nails and pots fly as projectiles), wards painted
## on the ground ahead, creatures moving by their brains' intents and hurting the player.
## The same order as GameLoop. A recording made here must replay to the same hashes.

const DT: float = 1.0 / 60.0
const EYE: float = 1.6

var session: Session
var query: GridWorldQuery = GridWorldQuery.new()
var position: Vector3 = Vector3.ZERO


func _init(seed_value: int) -> void:
	session = Session.new(&"replay_yard", seed_value, {})
	var player: PlayerState = session.player
	for weapon: StringName in [&"axe", &"nail_crank", &"shotgun"]:
		player.give_weapon(weapon)
	player.ammo[&"nails"] = 80
	player.ammo[&"shells"] = 20
	player.wards.append(&"sun")
	session.wards.selected = &"sun"
	player.add_limewash(100.0)
	query.block_line(Vector2i(-6, -14), Vector2i(6, -14))
	session.roster.spawn(&"wolf", Vector3(3, 0, -9), Vector3.BACK, &"w1", &"pack")
	session.roster.spawn(&"wolf", Vector3(-3, 0, -10), Vector3.BACK, &"w2", &"pack")
	session.roster.spawn(&"bubak", Vector3(0, 0, -12), Vector3.BACK, &"b1")
	session.motor.absorb(Vector3.ZERO, GroundReport.on_floor())


## A scripted player for recordings: walks at the pack, turns, fires the nail crank, paints
## a sun, switches to the shotgun and the axe, jumps and backs off. style changes the
## timing so several recordings cover different paths.
static func scripted(tick: int, style: int) -> TickInput:
	var input: TickInput = TickInput.new()
	var phase: int = (tick + style * 37) % 600
	input.yaw = sin(float(tick) * 0.013 * (1 + style)) * 0.6
	input.pitch = -0.05 + 0.04 * sin(float(tick) * 0.05)
	input.move = Vector2(0.0, -1.0) if phase < 240 else Vector2(sin(float(tick) * 0.1), 0.6)
	input.weapon_slot = 0
	if tick == 2:
		input.weapon_slot = 4
	if tick == 420 + style * 60:
		input.weapon_slot = 3
	if tick == 900:
		input.quick_axe_pressed = true
	input.fire_held = phase > 60 and phase < 380 and phase % 90 < 50
	input.fire_pressed = input.fire_held and phase % 90 == 61
	input.ward_pressed = phase >= 200 and phase < 230
	input.jump_pressed = phase % 150 == 10
	input.jump_held = phase % 150 < 20
	input.crouch_held = phase > 500 and phase < 540
	return input


func eye() -> Vector3:
	return position + Vector3.UP * EYE


func state_hash() -> int:
	return SessionHash.of(session, position)


func step(input: TickInput) -> void:
	if not session.player.is_alive():
		var still: TickInput = TickInput.new()
		still.yaw = input.yaw
		still.pitch = input.pitch
		input = still
	_move(input)
	_weapons(input)
	_wards(input)
	_projectiles()
	_creatures()
	session.player.step(DT)
	session.run.step(DT)


func _move(input: TickInput) -> void:
	var motor: PlayerMotor = session.motor
	motor.speed_factor = 0.5 if session.wards.is_painting() else 1.0
	var velocity: Vector3 = motor.step(input, DT)
	position += velocity * DT
	if position.y <= 0.0:
		position.y = 0.0
		velocity.y = maxf(velocity.y, 0.0)
	var report: GroundReport = (
		GroundReport.on_floor() if position.y <= 0.0 else GroundReport.in_air()
	)
	motor.absorb(velocity, report)


func _weapons(input: TickInput) -> void:
	var events: Array[WeaponEvent] = session.weapons.step(input, session.player, session.rng, DT)
	var aim: Vector3 = input.aim()
	for event: WeaponEvent in events:
		if event.kind != WeaponEvent.Kind.SHOT or not event.weapon.is_projectile():
			continue
		for offset: Vector2 in event.offsets:
			var direction: Vector3 = (aim + Vector3(offset.x, offset.y, 0.0) * 0.01).normalized()
			var shot: Projectile = session.projectiles.launch(
				event.weapon.projectile, eye(), direction, Projectile.Thrower.PLAYER, event.damage
			)
			shot.weapon = event.weapon
		session.roster.noise(eye(), event.weapon.noise_radius)


func _wards(input: TickInput) -> void:
	if input.ward_pressed and session.player.is_alive():
		var ahead: Vector3 = Vector3(input.forward().x, 0.0, input.forward().z).normalized()
		var report: SurfaceReport = SurfaceReport.at(position + ahead * 2.0, Vector3.UP, 2.5)
		report.aim = input.aim()
		var event: WardEvent = session.wards.paint(report, session.player)
		if event.kind == WardEvent.Kind.STARTED:
			session.weapons.blocked = session.wards.defs[session.wards.selected].paint_seconds
	session.wards.step(DT)
	session.wards.affect(session.roster.creatures)


func _projectiles() -> void:
	var events: Array[ProjectileEvent] = session.projectiles.step(
		DT, session.roster.creatures, position, query, session.wards
	)
	for event: ProjectileEvent in events:
		ProjectileRules.apply(event, session.roster, query, eye())
		if event.kind == ProjectileEvent.Kind.HIT_PLAYER and session.player.is_alive():
			session.hurt_player(event.projectile.damage * session.roster.damage_factor)


func _creatures() -> void:
	var alive: bool = session.player.is_alive()
	var context: BrainContext = session.roster.step(DT, position, eye(), alive, query)
	if context.player_damage > 0.0 and alive:
		session.hurt_player(context.player_damage)
	for creature: CreatureState in session.roster.creatures:
		if creature.is_alive() and not creature.fled:
			_walk(creature, session.roster.brain_of(creature.id).intent)


func _walk(creature: CreatureState, intent: Intent) -> void:
	if intent.move != Intent.Move.STAND:
		var offset: Vector3 = intent.target - creature.position
		offset.y = 0.0
		if offset.length_squared() > 0.0001:
			creature.position += offset.normalized() * minf(intent.speed * DT, offset.length())
			creature.facing = offset.normalized()
	creature.position += creature.push * DT
	creature.push = creature.push.move_toward(Vector3.ZERO, 30.0 * DT)
