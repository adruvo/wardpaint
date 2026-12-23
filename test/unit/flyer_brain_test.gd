extends GdUnitTestSuite
## The bludička: it hovers round the player at a height, backs off from a player who comes
## close, spits homing sparks, shields creatures near it, and a nail holds it on a wall.

var _driver: CreatureDriver


func before_test() -> void:
	_driver = CreatureDriver.new(5)


func _wisp(where: Vector3) -> CreatureState:
	return _driver.roster.spawn(&"bludicka", where, Vector3.BACK, &"", &"", true)


func test_a_wisp_spawns_in_the_air_and_keeps_to_its_hover_band() -> void:
	var wisp: CreatureState = _wisp(Vector3(0, 0, -20))
	assert_float(wisp.position.y).is_greater_equal(wisp.def.hover_min)
	var lowest: float = INF
	var highest: float = -INF
	for index: int in 600:
		_driver.tick()
		if index > 120:
			lowest = minf(lowest, wisp.position.y)
			highest = maxf(highest, wisp.position.y)
	assert_float(lowest).is_greater_equal(wisp.def.hover_min - 0.1)
	assert_float(highest).is_less_equal(wisp.def.hover_max + 0.1)
	assert_float(highest - lowest).is_greater(0.5)


func test_a_wisp_hovers_between_its_keep_distances_and_flies_round() -> void:
	var wisp: CreatureState = _wisp(Vector3(0, 0, -20))
	_driver.run(4.0)
	var start: Vector3 = Vector3(wisp.position.x, 0.0, wisp.position.z)
	assert_str(String(_driver.state_of(wisp))).is_not_equal("approach")
	assert_object(_driver.roster.brain_of(wisp.id)._states[&"hover"]).is_instanceof(HoverState)
	for index: int in 240:
		_driver.tick()
		var flat: float = Vector2(wisp.position.x, wisp.position.z).length()
		assert_float(flat).is_between(wisp.def.keep_min - 0.5, wisp.def.keep_max + 0.5)
	var now: Vector3 = Vector3(wisp.position.x, 0.0, wisp.position.z)
	assert_float(start.angle_to(now)).is_greater(0.3)


func test_a_wisp_backs_away_fast_from_a_player_who_comes_close() -> void:
	var wisp: CreatureState = _wisp(Vector3(0, 0, -10))
	_driver.run(2.0)
	_driver.player = Vector3(wisp.position.x, 0.0, wisp.position.z + 2.0)
	_driver.run(0.2)
	var brain: Brain = _driver.roster.brain_of(wisp.id)
	assert_float(brain.intent.speed).is_equal(wisp.def.run_speed)
	_driver.run(2.0)
	var gap: Vector3 = wisp.position - _driver.player
	assert_float(Vector2(gap.x, gap.z).length()).is_greater(wisp.def.shy_distance)


func test_a_wisp_launches_homing_sparks_on_its_cooldown() -> void:
	var wisp: CreatureState = _wisp(Vector3(0, 0, -10))
	var first: Projectile = null
	var launches: int = 0
	var seen: Array[int] = []
	for index: int in 600:
		_driver.tick()
		for shot: Projectile in _driver.roster.projectiles.shots:
			if not seen.has(shot.id):
				seen.append(shot.id)
				launches += 1
				first = shot if first == null else first
	assert_int(launches).is_between(2, roundi(10.0 / wisp.def.first_attack().cooldown_seconds))
	assert_str(String(first.def.id)).is_equal("spark")
	assert_int(first.thrower).is_equal(Projectile.Thrower.CREATURE)
	assert_float(first.def.homing_degrees).is_greater(0.0)


func test_a_wisp_halves_the_damage_creatures_near_it_take() -> void:
	var wisp: CreatureState = _wisp(Vector3(0, 0, -20))
	var near: CreatureState = _driver.roster.spawn(&"bubak", Vector3(2, 0, -20), Vector3.BACK)
	var far: CreatureState = _driver.roster.spawn(&"bubak", Vector3(20, 0, -20), Vector3.BACK)
	wisp.position = Vector3(0, 2, -20)
	_driver.roster.step(1.0 / 60.0, Vector3(0, 0, 40), Vector3(0, 1.6, 40), true, _driver.query)
	assert_float(near.shield).is_equal(wisp.def.shield_factor)
	assert_float(far.shield).is_equal(1.0)
	assert_float(wisp.shield).is_equal(1.0)
	var before: float = near.health
	near.take_hit(20.0, Vector3.FORWARD, 0.0)
	assert_float(before - near.health).is_equal_approx(20.0 * wisp.def.shield_factor, 0.001)


func test_one_axe_hit_kills_a_wisp() -> void:
	var wisp: CreatureState = _wisp(Vector3(0, 0, -20))
	var axe: WeaponDef = null
	for weapon: WeaponDef in ContentLibrary.weapons():
		if weapon.id == &"axe":
			axe = weapon
	assert_object(axe).is_not_null()
	assert_float(axe.damage).is_greater_equal(wisp.def.health)


func test_a_nailed_wisp_hangs_on_the_wall_until_the_pin_lets_go() -> void:
	var wisp: CreatureState = _wisp(Vector3(0, 0, -20))
	_driver.query.block(Vector2i(0, -22))
	wisp.position = Vector3(0.5, 2.0, -20.0)
	var pinned: bool = ProjectileRules.pin(wisp, wisp.position, Vector3(0, 0, -1), _driver.query)
	assert_bool(pinned).is_true()
	assert_float(wisp.pin_point.z).is_greater(-21.0)
	_driver.tick()
	assert_str(String(_driver.state_of(wisp))).is_equal("pinned")
	assert_object(_driver.roster.brain_of(wisp.id)._state).is_instanceof(PinnedState)
	var held: Vector3 = wisp.position
	_driver.run(wisp.def.pin_seconds - 0.2)
	assert_vector(wisp.position).is_equal(held)
	_driver.run(0.5)
	assert_str(String(_driver.state_of(wisp))).is_not_equal("pinned")


func test_a_nail_with_no_wall_behind_does_not_pin() -> void:
	var wisp: CreatureState = _wisp(Vector3(0, 0, -20))
	var pinned: bool = ProjectileRules.pin(wisp, wisp.position, Vector3(0, 0, -1), _driver.query)
	assert_bool(pinned).is_false()
	assert_bool(wisp.is_pinned()).is_false()
