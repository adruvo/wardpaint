extends GdUnitTestSuite

var _driver: CreatureDriver
var _markers: Dictionary[StringName, Vector3] = {
	&"gate": Vector3(0, 0, -20), &"barn": Vector3(10, 0, -20), &"close": Vector3(0, 0, -3)
}


func before_test() -> void:
	_driver = CreatureDriver.new(3)


func _spawn(kind: StringName, marker: StringName, delay: float = 0.0) -> SpawnDef:
	var spawn: SpawnDef = SpawnDef.new()
	spawn.creature = kind
	spawn.marker = marker
	spawn.delay = delay
	return spawn


func _wave(spawns: Array[SpawnDef], after_left: int = 0) -> WaveDef:
	var wave: WaveDef = WaveDef.new()
	wave.spawns = spawns
	wave.after_left = after_left
	return wave


func _encounter(waves: Array[WaveDef]) -> EncounterDef:
	var def: EncounterDef = EncounterDef.new()
	def.id = &"yard"
	def.waves = waves
	return def


func _kill_all() -> void:
	for creature: CreatureState in _driver.roster.creatures:
		_driver.roster.hit(creature.id, 999.0, Vector3.FORWARD, 0.0, Vector3.ZERO)


func test_waves_follow_each_other_and_the_encounter_finishes() -> void:
	var director: EncounterDirector = EncounterDirector.new(_markers)
	var def: EncounterDef = _encounter(
		[
			_wave([_spawn(&"bubak", &"gate"), _spawn(&"bubak", &"barn", 0.5)]),
			_wave([_spawn(&"wolf", &"gate")]),
		]
	)
	assert_int(def.spawn_count()).is_equal(3)
	assert_bool(director.start(def)).is_true()
	assert_bool(director.start(def)).is_false()
	var made: Array[CreatureState] = director.step(0.1, _driver.roster, Vector3.UP, _driver.query)
	assert_int(made.size()).is_equal(1)
	made = director.step(0.5, _driver.roster, Vector3.UP, _driver.query)
	assert_int(made.size()).is_equal(1)
	made = director.step(0.1, _driver.roster, Vector3.UP, _driver.query)
	assert_int(made.size()).is_equal(0)
	_kill_all()
	made = director.step(0.1, _driver.roster, Vector3.UP, _driver.query)
	assert_int(made.size()).is_equal(1)
	assert_str(String(made[0].def.id)).is_equal("wolf")
	assert_bool(director.is_finished(&"yard")).is_false()
	_kill_all()
	director.step(0.1, _driver.roster, Vector3.UP, _driver.query)
	assert_bool(director.is_finished(&"yard")).is_true()
	assert_bool(director.any_running()).is_false()


func test_never_spawns_in_view_within_eight_metres() -> void:
	var director: EncounterDirector = EncounterDirector.new(_markers)
	director.start(_encounter([_wave([_spawn(&"bubak", &"close")])]))
	var eye: Vector3 = Vector3(0, 1.6, 0)
	assert_int(director.step(0.1, _driver.roster, eye, _driver.query).size()).is_equal(0)
	_driver.query.block(Vector2i(0, -2))
	assert_int(director.step(0.1, _driver.roster, eye, _driver.query).size()).is_equal(1)


func test_spawn_ids_are_stable() -> void:
	var director: EncounterDirector = EncounterDirector.new(_markers)
	director.start(_encounter([_wave([_spawn(&"bubak", &"gate")])]))
	var made: Array[CreatureState] = director.step(0.1, _driver.roster, Vector3.UP, _driver.query)
	assert_str(String(made[0].spawn_id)).is_equal("yard/0/0")
	assert_str(String(EncounterDirector.spawn_id_of(&"yard", 1, 2))).is_equal("yard/1/2")


func test_finished_encounters_do_not_start_again() -> void:
	var director: EncounterDirector = EncounterDirector.new(_markers)
	director.mark_finished(&"yard")
	assert_bool(director.start(_encounter([_wave([_spawn(&"bubak", &"gate")])]))).is_false()


func test_intensity_rises_in_a_fight_and_falls_after() -> void:
	var director: EncounterDirector = EncounterDirector.new(_markers)
	director.start(_encounter([_wave([_spawn(&"bubak", &"gate"), _spawn(&"bubak", &"barn")])]))
	for index: int in 60:
		director.step(1.0 / 60.0, _driver.roster, Vector3.UP, _driver.query)
	assert_float(director.intensity).is_greater(0.4)
	_kill_all()
	for index: int in 600:
		director.step(1.0 / 60.0, _driver.roster, Vector3.UP, _driver.query)
	assert_float(director.intensity).is_equal_approx(0.0, 0.001)
