extends GdUnitTestSuite
## The pad's weapon wheel: Y tapped cycles the ward, Y held opens the wheel, the stick
## points at a carried weapon, letting go takes it; time slows only where gdd.md says.

var _all: Array[int] = [1, 2, 3, 4, 5, 6]


func test_a_short_press_is_a_tap() -> void:
	var wheel: WeaponWheel = WeaponWheel.new()
	wheel.press()
	assert_int(wheel.step(0.1)).is_equal(WeaponWheel.Happening.NONE)
	assert_int(wheel.release()).is_equal(WeaponWheel.Happening.TAP)
	assert_bool(wheel.is_open).is_false()


func test_holding_opens_and_letting_go_closes() -> void:
	var wheel: WeaponWheel = WeaponWheel.new()
	wheel.press()
	wheel.step(0.2)
	assert_int(wheel.step(0.06)).is_equal(WeaponWheel.Happening.OPENED)
	assert_bool(wheel.is_open).is_true()
	assert_int(wheel.step(1.0)).is_equal(WeaponWheel.Happening.NONE)
	wheel.point(Vector2(0.0, 1.0), _all)
	assert_int(wheel.pointed).is_equal(4)
	assert_int(wheel.release()).is_equal(WeaponWheel.Happening.CLOSED)
	assert_int(wheel.pointed).is_equal(4)
	assert_int(wheel.release()).is_equal(WeaponWheel.Happening.NONE)


func test_sectors_run_clockwise_from_the_top() -> void:
	assert_int(WeaponWheel.sector(Vector2(0.0, -1.0))).is_equal(1)
	assert_int(WeaponWheel.sector(Vector2(0.87, -0.5))).is_equal(2)
	assert_int(WeaponWheel.sector(Vector2(0.87, 0.5))).is_equal(3)
	assert_int(WeaponWheel.sector(Vector2(0.0, 1.0))).is_equal(4)
	assert_int(WeaponWheel.sector(Vector2(-0.87, 0.5))).is_equal(5)
	assert_int(WeaponWheel.sector(Vector2(-0.87, -0.5))).is_equal(6)
	for slot: int in range(1, 7):
		assert_int(WeaponWheel.sector(WeaponWheel.direction(slot))).is_equal(slot)


func test_weapons_not_carried_and_a_resting_stick_point_at_nothing_new() -> void:
	var wheel: WeaponWheel = WeaponWheel.new()
	wheel.press()
	wheel.step(1.0)
	var carried: Array[int] = [1, 3]
	wheel.point(Vector2(0.0, -1.0), carried)
	assert_int(wheel.pointed).is_equal(1)
	wheel.point(Vector2(0.1, 0.1), carried)
	assert_int(wheel.pointed).is_equal(1)
	wheel.point(Vector2(0.87, -0.5), carried)
	assert_int(wheel.pointed).is_equal(0)
	wheel.cancel()
	assert_bool(wheel.is_open).is_false()
	assert_int(wheel.pointed).is_equal(0)


func test_time_slows_on_the_gentle_levels_outside_the_time_trial() -> void:
	var shepherd: DifficultyDef = Difficulty.by_level(DifficultyDef.Level.SHEPHERD)
	var pilgrim: DifficultyDef = Difficulty.by_level(DifficultyDef.Level.PILGRIM)
	var watch: DifficultyDef = Difficulty.by_level(DifficultyDef.Level.NIGHT_WATCH)
	var hollow: DifficultyDef = Difficulty.by_level(DifficultyDef.Level.HOLLOW_NIGHT)
	assert_bool(WeaponWheel.slows(pilgrim, false)).is_true()
	assert_bool(WeaponWheel.slows(shepherd, false)).is_true()
	assert_bool(WeaponWheel.slows(shepherd, true)).is_false()
	assert_bool(WeaponWheel.slows(watch, false)).is_false()
	assert_bool(WeaponWheel.slows(hollow, false)).is_false()
