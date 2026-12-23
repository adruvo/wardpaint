extends GdUnitTestSuite
## Creature projectiles: aiming with and without gravity, sparks that home in on the
## player, the curse bolt's slowing patch, and why floor wards do not touch a flyer.

const DT: float = 1.0 / 60.0

var _spark: ProjectileDef = load("res://content/projectiles/spark.tres")
var _curse: ProjectileDef = load("res://content/projectiles/curse_bolt.tres")


func _flight(def: ProjectileDef, from: Vector3, to: Vector3) -> Vector3:
	var velocity: Vector3 = Ballistics.launch_direction(from, to, def.speed, def.gravity)
	velocity *= def.speed
	var point: Vector3 = from
	var closest: Vector3 = from
	for index: int in 600:
		velocity.y -= def.gravity * DT
		point += velocity * DT
		if point.distance_to(to) < closest.distance_to(to):
			closest = point
	return closest


func test_without_gravity_a_shot_flies_straight_at_the_target() -> void:
	var direction: Vector3 = Ballistics.launch_direction(Vector3.ZERO, Vector3(0, 3, -4), 9, 0)
	assert_vector(direction).is_equal_approx(Vector3(0, 0.6, -0.8), Vector3.ONE * 0.001)


func test_an_arcing_bolt_thrown_on_the_low_arc_reaches_the_target() -> void:
	var from: Vector3 = Vector3(0, 6, -20)
	var to: Vector3 = Vector3(3, 1.2, 0)
	assert_float(_flight(_curse, from, to).distance_to(to)).is_less(0.3)


func test_a_target_out_of_reach_gets_the_farthest_throw() -> void:
	var direction: Vector3 = Ballistics.launch_direction(Vector3.ZERO, Vector3(0, 0, -200), 14, 6)
	assert_float(rad_to_deg(direction.angle_to(Vector3.FORWARD))).is_equal_approx(45.0, 0.01)


func test_a_spark_turns_toward_the_player_at_its_turn_rate() -> void:
	var system: ProjectileSystem = ProjectileSystem.new()
	var shot: Projectile = system.launch(
		_spark, Vector3(0, 1.2, -10), Vector3.RIGHT, Projectile.Thrower.CREATURE, 8.0
	)
	system.step(0.5, [], Vector3.ZERO, GridWorldQuery.new(), WardField.new([]))
	var turned: float = rad_to_deg(shot.velocity.angle_to(Vector3.RIGHT))
	assert_float(turned).is_equal_approx(_spark.homing_degrees * 0.5, 0.5)
	assert_float(shot.velocity.length()).is_equal_approx(_spark.speed, 0.001)


func test_a_spark_thrown_off_line_still_finds_a_player_standing_still() -> void:
	var system: ProjectileSystem = ProjectileSystem.new()
	var off_line: Vector3 = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(30.0))
	system.launch(_spark, Vector3(0, 1.2, -10), off_line, Projectile.Thrower.CREATURE, 8.0)
	var wards: WardField = WardField.new([])
	var query: GridWorldQuery = GridWorldQuery.new()
	var hit: bool = false
	for index: int in 180:
		for event: ProjectileEvent in system.step(DT, [], Vector3.ZERO, query, wards):
			hit = hit or event.kind == ProjectileEvent.Kind.HIT_PLAYER
	assert_bool(hit).is_true()


func test_a_side_step_dodges_the_first_pass_of_a_spark() -> void:
	var system: ProjectileSystem = ProjectileSystem.new()
	system.launch(_spark, Vector3(0, 1.2, -4), Vector3.BACK, Projectile.Thrower.CREATURE, 8.0)
	var wards: WardField = WardField.new([])
	var query: GridWorldQuery = GridWorldQuery.new()
	var player: Vector3 = Vector3.ZERO
	var hit: bool = false
	for index: int in 60:
		player.x += 6.0 * DT
		for event: ProjectileEvent in system.step(DT, [], player, query, wards):
			hit = hit or event.kind == ProjectileEvent.Kind.HIT_PLAYER
	assert_bool(hit).is_false()


func test_a_curse_bolt_leaves_a_slowing_patch_for_two_seconds() -> void:
	var patches: SlowPatches = SlowPatches.new()
	assert_object(patches.leave(_spark, Vector3.ZERO)).is_null()
	patches.leave(_curse, Vector3(0, 0, -5))
	assert_float(patches.factor_at(Vector3(0.5, 0, -5))).is_equal(_curse.patch_slow)
	assert_float(patches.factor_at(Vector3(0, 0, 0))).is_equal(1.0)
	assert_float(patches.factor_at(Vector3(0, 4, -5))).is_equal(1.0)
	patches.step(_curse.patch_seconds - 0.1)
	assert_float(patches.factor_at(Vector3(0, 0, -5))).is_equal(_curse.patch_slow)
	patches.step(0.2)
	assert_float(patches.factor_at(Vector3(0, 0, -5))).is_equal(1.0)
	assert_int(patches.patches.size()).is_equal(0)


func test_overlapping_patches_do_not_stack() -> void:
	var patches: SlowPatches = SlowPatches.new()
	patches.leave(_curse, Vector3.ZERO)
	patches.leave(_curse, Vector3(0.5, 0, 0))
	assert_float(patches.factor_at(Vector3(0.2, 0, 0))).is_equal(_curse.patch_slow)
	patches.clear()
	assert_float(patches.factor_at(Vector3.ZERO)).is_equal(1.0)


func test_floor_wards_never_touch_a_flyer_but_a_wall_ward_at_its_height_does() -> void:
	var wisp_def: CreatureDef = null
	var sun: WardDef = null
	for def: CreatureDef in ContentLibrary.creatures():
		if def.id == &"bludicka":
			wisp_def = def
	for def: WardDef in ContentLibrary.wards():
		if def.id == &"sun":
			sun = def
	var field: WardField = WardField.new([])
	var floor_ward: Ward = field.place(sun, Vector3.ZERO, Vector3.UP).ward
	var wall_ward: Ward = field.place(sun, Vector3(0, 2, -1), Vector3.BACK).ward
	var low: CreatureState = CreatureState.new(wisp_def, 1, Vector3(0, 0.3, 0))
	assert_bool(WardEffects.reaches(floor_ward, low)).is_false()
	var by_wall: CreatureState = CreatureState.new(wisp_def, 2, Vector3(0, 1.9, -0.9))
	assert_bool(WardEffects.reaches(wall_ward, by_wall)).is_true()
	var above: CreatureState = CreatureState.new(wisp_def, 3, Vector3(0, 4.5, -0.9))
	assert_bool(WardEffects.reaches(wall_ward, above)).is_false()
