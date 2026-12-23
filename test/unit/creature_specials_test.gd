extends GdUnitTestSuite
## The rules round the mora and the vodník (docs/gdd.md): soul pots take x2 and stagger him
## once each, salt puts his water out for 5 s, his water washes out floor wards, the mora
## smears the wall wards she crawls over and floor wards do not touch her on a wall, nothing
## reaches her inside her keyhole, his jet is aimed on a falling arc, and a pinned or
## hooked player is held or thrown.

const DT: float = 1.0 / 60.0

var _roster: CreatureRoster
var _wards: WardField
var _query: GridWorldQuery
var _pot: ProjectileDef = load("res://content/projectiles/salt_pot.tres")
var _jet: ProjectileDef = load("res://content/projectiles/water_jet.tres")
var _shotgun: WeaponDef = load("res://content/weapons/shotgun.tres")


func before_test() -> void:
	_roster = CreatureRoster.new(ContentLibrary.creatures(), SimRng.new(4))
	_wards = WardField.new(ContentLibrary.wards())
	_query = GridWorldQuery.new()


func _vodnik() -> CreatureState:
	return _roster.spawn(&"vodnik", Vector3(0, 0, -6), Vector3.BACK)


func test_a_hit_on_a_closed_pot_counts_double_and_opens_it_once() -> void:
	var vodnik: CreatureState = _vodnik()
	var def: CreatureDef = vodnik.def
	assert_int(vodnik.pots_closed.size()).is_equal(3)
	var centre: Vector3 = vodnik.local_point(def.pot_offsets[1])
	assert_float(centre.z).is_greater(vodnik.position.z)
	var hit: HitInfo = HitInfo.new()
	hit.point = centre + Vector3(0.05, 0.0, 0.05)
	DamageModel.mark_pot(hit, vodnik)
	assert_int(hit.pot).is_equal(1)
	var plain: HitInfo = HitInfo.new()
	plain.point = vodnik.core()
	DamageModel.mark_pot(plain, vodnik)
	assert_int(plain.pot).is_equal(-1)
	var doubled: float = DamageModel.damage_of(_shotgun, 10.0, hit)
	assert_float(doubled).is_equal_approx(10.0 * def.pot_multiplier, 0.001)
	var events: Array[CreatureEvent] = _roster.open_pots(vodnik.id, [1])
	assert_int(events.size()).is_equal(2)
	assert_int(events[0].kind).is_equal(CreatureEvent.Kind.POT_OPENED)
	assert_float(events[0].amount).is_equal(1.0)
	assert_int(events[1].kind).is_equal(CreatureEvent.Kind.STAGGERED)
	assert_float(vodnik.stagger_left).is_equal(def.stagger_seconds)
	assert_array(_roster.open_pots(vodnik.id, [1])).is_empty()
	DamageModel.mark_pot(hit, vodnik)
	assert_int(hit.pot).is_equal(-1)


func test_a_pot_hit_from_behind_misses_the_belt() -> void:
	var vodnik: CreatureState = _vodnik()
	assert_int(vodnik.pot_at(vodnik.local_point(Vector3(0.0, 0.92, -0.6)))).is_equal(-1)


func test_salt_on_the_vodnik_puts_his_water_out_for_five_seconds() -> void:
	var vodnik: CreatureState = _vodnik()
	var shot: Projectile = Projectile.new()
	shot.def = _pot
	shot.damage = 30.0
	var events: Array[CreatureEvent] = ProjectileRules.splash(
		vodnik.position, shot, _roster, _query, Vector3(0, 1.6, 0)
	)
	var doused: Array[CreatureEvent] = events.filter(
		func(event: CreatureEvent) -> bool: return event.kind == CreatureEvent.Kind.DOUSED
	)
	assert_int(doused.size()).is_equal(1)
	assert_float(vodnik.doused_left).is_equal(5.0)
	for index: int in roundi(5.0 / DT) + 1:
		vodnik.step_status(DT)
	assert_float(vodnik.doused_left).is_equal(0.0)


func test_salt_does_nothing_to_a_creature_without_water() -> void:
	var wolf: CreatureState = _roster.spawn(&"wolf", Vector3(0, 0, -6), Vector3.BACK)
	assert_bool(wolf.douse()).is_false()
	assert_array(_roster.douse(wolf.id)).is_empty()


func test_his_water_washes_out_floor_wards_where_it_lands_but_not_wall_wards() -> void:
	var floor_ward: WardEvent = _wards.place(_wards.defs[&"sun"], Vector3(0, 0, -4), Vector3.UP)
	var wall_ward: WardEvent = _wards.place(
		_wards.defs[&"star"], Vector3(0, 0.8, -4.5), Vector3.BACK
	)
	var shot: Projectile = Projectile.new()
	shot.def = _jet
	shot.thrower = Projectile.Thrower.CREATURE
	var landed: ProjectileEvent = ProjectileEvent.make(
		ProjectileEvent.Kind.BURST, shot, Vector3(0.5, 0, -4.2)
	)
	var events: Array[WardEvent] = ProjectileRules.wash(landed, _wards)
	assert_int(events.size()).is_equal(1)
	assert_int(events[0].kind).is_equal(WardEvent.Kind.WASHED)
	assert_bool(floor_ward.ward.acts()).is_false()
	assert_bool(wall_ward.ward.acts()).is_true()
	var salt: Projectile = Projectile.new()
	salt.def = _pot
	var dry: ProjectileEvent = ProjectileEvent.make(ProjectileEvent.Kind.BURST, salt, Vector3.ZERO)
	assert_array(ProjectileRules.wash(dry, _wards)).is_empty()


func test_the_mora_smears_a_wall_ward_once_per_crawl_over() -> void:
	var mora: CreatureState = _roster.spawn(&"mora", Vector3(0, 1.0, -4.3), Vector3.BACK)
	mora.inside = false
	var knot: WardEvent = _wards.place(_wards.defs[&"knot"], Vector3(0, 1.0, -4.5), Vector3.BACK)
	var before: float = knot.ward.def.lifetime - knot.ward.live_age
	assert_int(_smears(_wards.affect(_roster.creatures))).is_equal(0)
	mora.on_wall = true
	var events: Array[WardEvent] = _wards.affect(_roster.creatures)
	assert_int(_smears(events)).is_equal(1)
	assert_float(knot.ward.def.lifetime - knot.ward.live_age).is_equal_approx(before * 0.5, 0.01)
	assert_int(_smears(_wards.affect(_roster.creatures))).is_equal(0)
	mora.on_wall = false
	_wards.affect(_roster.creatures)
	mora.on_wall = true
	assert_int(_smears(_wards.affect(_roster.creatures))).is_equal(1)


func test_floor_wards_do_not_touch_the_mora_on_a_wall_or_inside_her_keyhole() -> void:
	var mora: CreatureState = _roster.spawn(&"mora", Vector3(0, 0, -4), Vector3.BACK)
	_wards.place(_wards.defs[&"sun"], Vector3(0, 0, -4), Vector3.UP)
	mora.inside = true
	_wards.affect(_roster.creatures)
	assert_bool(mora.is_burning()).is_false()
	mora.inside = false
	mora.on_wall = true
	_wards.affect(_roster.creatures)
	assert_bool(mora.is_burning()).is_false()
	mora.on_wall = false
	_wards.affect(_roster.creatures)
	assert_bool(mora.is_burning()).is_true()


func test_nothing_reaches_the_mora_inside_her_keyhole() -> void:
	var mora: CreatureState = _roster.spawn(&"mora", Vector3(0, 0, -6), Vector3.BACK)
	assert_bool(mora.inside).is_true()
	assert_bool(mora.targetable()).is_false()
	var flights: ProjectileSystem = ProjectileSystem.new()
	var nail: ProjectileDef = load("res://content/projectiles/nail.tres")
	flights.launch(nail, Vector3(0, 0.3, 0), Vector3.FORWARD, Projectile.Thrower.PLAYER, 10.0)
	var events: Array[ProjectileEvent] = []
	for index: int in 30:
		events.append_array(flights.step(DT, _roster.creatures, Vector3.ZERO, _query, _wards))
	for event: ProjectileEvent in events:
		assert_int(event.creature_id).is_equal(-1)
	var shot: Projectile = Projectile.new()
	shot.def = _pot
	shot.damage = 50.0
	ProjectileRules.splash(mora.position, shot, _roster, _query, Vector3.UP)
	assert_float(mora.health).is_equal(mora.def.health)


func test_the_low_arc_lands_on_its_target() -> void:
	var from: Vector3 = Vector3(0, 1.7, -12)
	var target: Vector3 = Vector3(0, 1.1, 0)
	var direction: Vector3 = Ballistics.direction(from, target, _jet.speed, _jet.gravity)
	assert_float(direction.y).is_between(0.0, 0.7)
	var position: Vector3 = from
	var velocity: Vector3 = direction * _jet.speed
	while position.z < target.z:
		velocity.y -= _jet.gravity * 0.001
		position += velocity * 0.001
	assert_float(position.y).is_equal_approx(target.y, 0.05)
	var far: Vector3 = Ballistics.direction(from, Vector3(0, 0, 200), _jet.speed, _jet.gravity)
	assert_float(rad_to_deg(asin(far.y))).is_equal_approx(45.0, 0.1)
	assert_vector(Ballistics.direction(from, from + Vector3.UP, 10.0, 9.0)).is_equal(Vector3.UP)


func test_a_held_player_can_neither_walk_nor_jump_and_a_shove_lifts_them() -> void:
	var motor: PlayerMotor = PlayerMotor.new(ContentLibrary.motor())
	motor.absorb(Vector3.ZERO, GroundReport.on_floor())
	motor.held = true
	var input: TickInput = TickInput.new()
	input.move = Vector2(0.0, 1.0)
	input.jump_pressed = true
	for index: int in 10:
		var velocity: Vector3 = motor.step(input, DT)
		motor.absorb(velocity, GroundReport.on_floor())
	assert_float(motor.horizontal_speed()).is_equal(0.0)
	assert_float(motor.velocity.y).is_less_equal(0.0)
	motor.held = false
	motor.shove(Vector3(0, 6, -15))
	assert_bool(motor.grounded).is_false()
	assert_float(motor.velocity.z).is_equal(-15.0)


func test_every_creature_throw_is_slower_than_a_slide() -> void:
	var slide: float = ContentLibrary.motor().slide_speed
	for def: CreatureDef in ContentLibrary.creatures():
		for attack: AttackDef in def.attacks:
			if attack.projectile != null:
				assert_float(attack.projectile.speed).is_less(slide)
	var vodnik: CreatureDef = load("res://content/creatures/vodnik.tres")
	assert_object(vodnik.attack_named(&"hook")).is_not_null()
	assert_object(vodnik.attack_named(&"nothing")).is_null()


func _smears(events: Array[WardEvent]) -> int:
	var smeared: Callable = func(event: WardEvent) -> bool:
		return event.kind == WardEvent.Kind.SMEARED
	return events.filter(smeared).size()
