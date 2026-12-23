extends GdUnitTestSuite
## The striga: she keeps 15 to 25 m from the player, leaps between perches in that band,
## throws arcing curse bolts, erases the nearest ward within reach, and a hit breaks the
## erasing off for a while.

var _driver: CreatureDriver
var _sun: WardDef


func before_test() -> void:
	_driver = CreatureDriver.new(9)
	for def: WardDef in ContentLibrary.wards():
		if def.id == &"sun":
			_sun = def


func _striga(where: Vector3) -> CreatureState:
	return _driver.roster.spawn(&"striga", where, Vector3.BACK, &"", &"", true)


func _ward_at(point: Vector3) -> Ward:
	return _driver.roster.wards.place(_sun, point, Vector3.UP).ward


func test_a_striga_walks_back_into_her_band_when_the_player_is_close() -> void:
	var striga: CreatureState = _striga(Vector3(0, 0, -6))
	_driver.run(1.0)
	var brain: Brain = _driver.roster.brain_of(striga.id)
	assert_object(brain._states[&"keep_distance"]).is_instanceof(KeepDistanceState)
	_driver.run(11.0)
	var flat: float = Vector2(striga.position.x, striga.position.z).length()
	assert_float(flat).is_greater_equal(striga.def.keep_min - 0.5)


func test_a_striga_comes_closer_when_the_player_is_far() -> void:
	var striga: CreatureState = _striga(Vector3(0, 0, -40))
	_driver.run(12.0)
	var flat: float = Vector2(striga.position.x, striga.position.z).length()
	assert_float(flat).is_less_equal(striga.def.keep_max + 0.5)


func test_a_striga_throws_curse_bolts_that_arc() -> void:
	_striga(Vector3(0, 0, -20))
	_driver.run(4.0)
	var shots: Array[Projectile] = _driver.roster.projectiles.shots
	assert_int(shots.size()).is_greater(0)
	assert_str(String(shots[0].def.id)).is_equal("curse_bolt")
	assert_float(shots[0].velocity.y).is_greater(0.0)
	assert_float(shots[0].def.patch_seconds).is_equal(2.0)


func test_a_striga_leaps_to_a_perch_in_her_band_and_stays_on_it() -> void:
	var striga: CreatureState = _striga(Vector3(0, 0, -6))
	var roof: Vector3 = Vector3(4, 4, -20)
	_driver.roster.perches = [Vector3(1, 3, -8), roof, Vector3(0, 3, -60)]
	var leapt: bool = false
	for index: int in 600:
		_driver.tick()
		var brain: Brain = _driver.roster.brain_of(striga.id)
		if brain.state_name == &"leap":
			leapt = true
			assert_object(brain._state).is_instanceof(LeapState)
	assert_bool(leapt).is_true()
	assert_int(_driver.count(CreatureEvent.Kind.LEAPT)).is_equal(1)
	assert_float(striga.position.distance_to(roof)).is_less(0.5)
	assert_bool(striga.perched).is_true()


func test_a_perched_striga_holds_on_while_the_player_steps_a_little() -> void:
	var striga: CreatureState = _striga(Vector3(4, 4, -20))
	striga.perched = true
	_driver.roster.perches = [Vector3(4, 4, -20), Vector3(-6, 4, -30)]
	_driver.player = Vector3(0, 0, -6)
	_driver.run(4.0)
	assert_int(_driver.count(CreatureEvent.Kind.LEAPT)).is_equal(0)
	assert_float(striga.position.distance_to(Vector3(4, 4, -20))).is_less(0.1)


func test_a_striga_erases_the_nearest_ward_within_reach() -> void:
	var striga: CreatureState = _striga(Vector3(0, 0, -20))
	var near: Ward = _ward_at(Vector3(0, 0, -14))
	var far: Ward = _ward_at(Vector3(0, 0, -2))
	var erased: bool = false
	for index: int in 300:
		_driver.tick()
		erased = erased or not near.acts()
	assert_bool(erased).is_true()
	assert_bool(far.acts()).is_true()


func test_erasing_takes_its_full_time() -> void:
	var striga: CreatureState = _striga(Vector3(0, 0, -20))
	var ward: Ward = _ward_at(Vector3(0, 0, -15))
	var ticks: int = 0
	while ward.acts() and ticks < 600:
		_driver.tick()
		ticks += 1
	assert_float(float(ticks) / 60.0).is_greater_equal(striga.def.erase_seconds - 0.05)


func test_a_hit_breaks_off_the_erasing_and_she_waits_before_trying_again() -> void:
	var striga: CreatureState = _striga(Vector3(0, 0, -20))
	var ward: Ward = _ward_at(Vector3(0, 0, -15))
	var brain: Brain = _driver.roster.brain_of(striga.id)
	for index: int in 200:
		_driver.tick()
		if brain.state_name == &"erase" and ward.erase_progress > 0.3:
			break
	assert_str(String(brain.state_name)).is_equal("erase")
	assert_object(brain._state).is_instanceof(EraseWardState)
	_driver.roster.hit(striga.id, 10.0, Vector3.FORWARD, 0.0, Vector3.ZERO)
	_driver.tick()
	assert_str(String(brain.state_name)).is_not_equal("erase")
	assert_float(brain.erase_cooldown).is_greater(0.0)
	assert_bool(ward.acts()).is_true()
	_driver.run(striga.def.erase_cooldown * 0.5)
	assert_str(String(brain.state_name)).is_not_equal("erase")
