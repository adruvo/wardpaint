extends GdUnitTestSuite
## Things in flight: nails hit the first body on their path, salt pots fall, bounce once off
## a wall, burst on a creature or when their time runs out and splash through no wall;
## creature shots are slowed by the difficulty and by knot wards.

const DT: float = 1.0 / 60.0

var _system: ProjectileSystem
var _query: GridWorldQuery
var _wards: WardField
var _roster: CreatureRoster
var _nail: ProjectileDef = load("res://content/projectiles/nail.tres")
var _pot: ProjectileDef = load("res://content/projectiles/salt_pot.tres")


func before_test() -> void:
	_system = ProjectileSystem.new()
	_query = GridWorldQuery.new()
	_wards = WardField.new(ContentLibrary.wards())
	_roster = CreatureRoster.new(ContentLibrary.creatures(), SimRng.new(3))


func _run(seconds: float) -> Array[ProjectileEvent]:
	var events: Array[ProjectileEvent] = []
	for index: int in roundi(seconds / DT):
		events.append_array(_system.step(DT, _roster.creatures, Vector3(0, 0, 30), _query, _wards))
	return events


func _kinds(events: Array[ProjectileEvent]) -> Array[ProjectileEvent.Kind]:
	var kinds: Array[ProjectileEvent.Kind] = []
	for event: ProjectileEvent in events:
		kinds.append(event.kind)
	return kinds


func test_a_nail_hits_the_nearest_creature_on_its_path() -> void:
	var near: CreatureState = _roster.spawn(&"bubak", Vector3(0, 0, -10), Vector3.BACK)
	_roster.spawn(&"bubak", Vector3(0, 0, -20), Vector3.BACK)
	_system.launch(_nail, Vector3(0, 1.2, 0), Vector3.FORWARD, Projectile.Thrower.PLAYER, 14.0)
	var events: Array[ProjectileEvent] = _run(0.1)
	assert_int(events.size()).is_equal(1)
	assert_int(events[0].kind).is_equal(ProjectileEvent.Kind.HIT_CREATURE)
	assert_int(events[0].creature_id).is_equal(near.id)
	assert_int(_system.shots.size()).is_equal(0)


func test_a_nail_stops_in_a_wall_before_the_creature_behind_it() -> void:
	_query.block_line(Vector2i(-2, -6), Vector2i(2, -6))
	_roster.spawn(&"bubak", Vector3(0, 0, -10), Vector3.BACK)
	_system.launch(_nail, Vector3(0, 1.2, 0), Vector3.FORWARD, Projectile.Thrower.PLAYER, 14.0)
	var events: Array[ProjectileEvent] = _run(0.1)
	assert_array(_kinds(events)).contains_exactly([ProjectileEvent.Kind.HIT_WORLD])
	assert_int(events[0].matter).is_equal(Matter.Kind.WOOD)


func test_a_pot_falls_bounces_once_off_a_wall_and_bursts_on_the_ground() -> void:
	_query.block_line(Vector2i(-3, -4), Vector2i(3, -4))
	_system.launch(_pot, Vector3(0, 1.5, 0), Vector3.FORWARD, Projectile.Thrower.PLAYER, 90.0)
	var events: Array[ProjectileEvent] = _run(3.0)
	var kinds: Array[ProjectileEvent.Kind] = _kinds(events)
	assert_array(kinds).contains_exactly([ProjectileEvent.Kind.BOUNCE, ProjectileEvent.Kind.BURST])
	assert_float(events[0].normal.z).is_greater(0.5)
	assert_float(events[1].point.z).is_greater(-4.0)
	assert_float(events[1].point.y).is_less(0.2)


func test_a_pot_bursts_on_a_creature_and_splashes_its_neighbours() -> void:
	var hit: CreatureState = _roster.spawn(&"bubak", Vector3(0, 0, -6), Vector3.BACK)
	var near: CreatureState = _roster.spawn(&"bubak", Vector3(1.5, 0, -7), Vector3.BACK)
	var far: CreatureState = _roster.spawn(&"bubak", Vector3(6, 0, -6), Vector3.BACK)
	var shot: Projectile = _system.launch(
		_pot, Vector3(0, 1.4, 0), Vector3.FORWARD, Projectile.Thrower.PLAYER, 30.0
	)
	var events: Array[ProjectileEvent] = _run(1.0)
	assert_int(events.size()).is_equal(1)
	assert_int(events[0].kind).is_equal(ProjectileEvent.Kind.BURST)
	assert_int(events[0].creature_id).is_equal(hit.id)
	ProjectileRules.apply(events[0], _roster, _query, Vector3(0, 1.6, 0))
	assert_float(hit.health).is_less(near.health)
	assert_float(near.health).is_less(near.def.health)
	assert_float(far.health).is_equal(far.def.health)
	assert_float(near.push.length()).is_greater(0.0)
	assert_object(shot).is_not_null()


func test_splash_does_not_pass_through_a_wall() -> void:
	var behind: CreatureState = _roster.spawn(&"bubak", Vector3(0, 0, -2.2), Vector3.BACK)
	_query.block_line(Vector2i(-2, -2), Vector2i(2, -2))
	var shot: Projectile = Projectile.new()
	shot.def = _pot
	shot.damage = 90.0
	ProjectileRules.splash(Vector3(0, 0, -0.5), shot, _roster, _query, Vector3.UP)
	assert_float(behind.health).is_equal(behind.def.health)


func test_splash_falls_off_to_the_edge() -> void:
	var creature: CreatureState = _roster.spawn(&"wolf", Vector3(0, 0, 0), Vector3.BACK)
	var at_edge: float = ProjectileRules.distance_to_body(Vector3(3.5, 0.3, 0), creature)
	assert_float(at_edge).is_equal_approx(3.5 - creature.def.radius, 0.01)
	assert_float(ProjectileRules.distance_to_body(Vector3(0, 0.3, 0), creature)).is_equal(0.0)


func test_creature_shots_slow_with_the_difficulty_and_in_a_knot() -> void:
	var spark: ProjectileDef = ProjectileDef.new()
	spark.speed = 10.0
	spark.lifetime = 5.0
	_system.creature_speed_factor = 0.5
	var shot: Projectile = _system.launch(
		spark, Vector3(0, 1.0, 0), Vector3.FORWARD, Projectile.Thrower.CREATURE, 8.0
	)
	_run(1.0)
	assert_float(shot.position.z).is_equal_approx(-5.0, 0.05)
	_system.creature_speed_factor = 1.0
	_wards.place(_wards.defs[&"knot"], Vector3(0, 0, -6), Vector3.UP)
	var before: float = shot.position.z
	_run(0.5)
	assert_float(before - shot.position.z).is_less(5.0 * 0.5)


func test_a_creature_shot_hits_the_player_column() -> void:
	var spark: ProjectileDef = ProjectileDef.new()
	spark.speed = 20.0
	spark.lifetime = 5.0
	_system.launch(spark, Vector3(0, 1.0, 20), Vector3.BACK, Projectile.Thrower.CREATURE, 8.0)
	var events: Array[ProjectileEvent] = _run(1.0)
	assert_array(_kinds(events)).contains_exactly([ProjectileEvent.Kind.HIT_PLAYER])


func test_the_budget_drops_the_oldest() -> void:
	for index: int in ProjectileSystem.MAX_LIVE + 5:
		_system.launch(_nail, Vector3.ZERO, Vector3.UP, Projectile.Thrower.PLAYER, 1.0)
	assert_int(_system.shots.size()).is_equal(ProjectileSystem.MAX_LIVE)
	assert_int(_system.shots[0].id).is_equal(6)
	_system.clear()
	assert_int(_system.shots.size()).is_equal(0)


func test_column_hit_enters_from_the_side_and_from_above() -> void:
	var side: float = ProjectileSystem.column_hit(
		Vector3(-2, 1, 0), Vector3(2, 1, 0), Vector3.ZERO, 0.5, 2.0
	)
	assert_float(side).is_equal_approx(0.375, 0.001)
	var above: float = ProjectileSystem.column_hit(
		Vector3(0, 4, 0), Vector3(0, 0, 0), Vector3.ZERO, 0.5, 2.0
	)
	assert_float(above).is_equal_approx(0.5, 0.001)
	var miss: float = ProjectileSystem.column_hit(
		Vector3(-2, 1, 3), Vector3(2, 1, 3), Vector3.ZERO, 0.5, 2.0
	)
	assert_float(miss).is_equal(-1.0)
