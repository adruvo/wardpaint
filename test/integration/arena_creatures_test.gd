extends GdUnitTestSuite
## The bludička, the striga and the alpha wolf in the proving yard with real bodies, the
## real physics and the views: the wisp hangs in the air and its sparks fly, the striga
## takes a roof and scrubs a ward away, the alpha calls his pack.

const LEVEL: String = "res://content/levels/arena.json"

var _dir: String


func before() -> void:
	_dir = create_temp_dir("arena")
	DevTools.force_automated = true


func after() -> void:
	DevTools.force_automated = false
	LevelLaunch.start(LevelLaunch.FIRST_LEVEL, LevelLaunch.Mode.NEW)


func before_test() -> void:
	Settings.use_path(_dir.path_join("settings.cfg"))
	Settings.set_language("en")
	Save.use_path(_dir.path_join("save.json"))
	Save.data["run"] = {}


func _start() -> LevelRunner:
	LevelLaunch.start(LEVEL, LevelLaunch.Mode.NEW)
	var runner: GdUnitSceneRunner = scene_runner(LevelLaunch.SCENE)
	await runner.simulate_frames(3)
	var level: LevelRunner = runner.scene() as LevelRunner
	return level


func _ground(level: LevelRunner, x: float, z: float) -> Vector3:
	return Vector3(x, level.world.terrain.height_at(x, z), z)


func _frames(level: LevelRunner, count: int) -> void:
	for frame: int in count:
		await level.get_tree().physics_frame


func test_the_arena_gives_the_striga_her_perches() -> void:
	var level: LevelRunner = await _start()
	assert_int(level.session.perches.size()).is_equal(
		LevelData.points(level.data.root, "perches").size()
	)
	for perch: Vector3 in level.session.perches:
		assert_float(perch.y).is_greater(level.world.terrain.height_at(perch.x, perch.z) + 1.0)


func test_a_wisp_hangs_in_the_air_with_its_light_and_its_sparks_fly() -> void:
	var level: LevelRunner = await _start()
	level.player.teleport(_ground(level, 0.0, -44.0) + Vector3.UP * 0.6)
	var shots: Array[ProjectileEvent] = []
	level.loop.projectile_happened.connect(
		func(event: ProjectileEvent) -> void: shots.append(event)
	)
	var wisp: CreatureState = level.loop.spawn(
		&"bludicka", _ground(level, 0.0, -54.0), Vector3.BACK, &"", true
	)
	await _frames(level, 240)
	var floor_y: float = level.world.terrain.height_at(wisp.position.x, wisp.position.z)
	assert_float(wisp.position.y - floor_y).is_between(wisp.def.hover_min - 0.3, 4.6)
	var body: CreatureBody = level.loop.body_of(wisp.id)
	assert_int(body.find_children("*", "OmniLight3D", true, false).size()).is_greater(0)
	var launched: Array[ProjectileEvent] = shots.filter(
		func(event: ProjectileEvent) -> bool: return event.kind == ProjectileEvent.Kind.LAUNCHED
	)
	assert_bool(launched.is_empty()).is_false()
	var feedback: Array[Node] = level.find_children("*", "CreatureShotFeedback", true, false)
	assert_int(feedback.size()).is_equal(1)


func test_the_striga_takes_a_roof_and_scrubs_away_a_ward_near_her() -> void:
	var level: LevelRunner = await _start()
	level.player.teleport(_ground(level, 0.0, -64.0) + Vector3.UP * 0.6)
	var sun: WardDef = level.session.wards.defs[&"sun"]
	var ward: Ward = level.session.wards.place(sun, _ground(level, 4.0, -72.0), Vector3.UP).ward
	var striga: CreatureState = level.loop.spawn(
		&"striga", _ground(level, 3.0, -80.0), Vector3.BACK, &"", true
	)
	var events: Array[WardEvent] = []
	level.loop.ward_happened.connect(func(event: WardEvent) -> void: events.append(event))
	var perched: bool = false
	for second: int in 12:
		await _frames(level, 60)
		perched = perched or striga.perched
	assert_bool(perched).is_true()
	var erased: Array[WardEvent] = events.filter(
		func(event: WardEvent) -> bool: return event.kind == WardEvent.Kind.ERASED
	)
	assert_bool(erased.is_empty()).is_false()
	assert_bool(ward.acts()).is_false()


func test_the_alpha_howls_and_his_pack_holds_after_losses() -> void:
	var level: LevelRunner = await _start()
	level.player.teleport(_ground(level, 0.0, -93.0) + Vector3.UP * 0.6)
	var howls: Array[CreatureEvent] = []
	level.loop.creature_happened.connect(
		func(event: CreatureEvent) -> void:
			if event.kind == CreatureEvent.Kind.HOWL:
				howls.append(event)
	)
	var alpha: CreatureState = level.loop.spawn(
		&"alpha_wolf", _ground(level, 0.0, -106.0), Vector3.BACK, &"yard", true
	)
	var wolves: Array[CreatureState] = []
	for x: float in [-6.0, 6.0]:
		wolves.append(
			level.loop.spawn(&"wolf", _ground(level, x, -104.0), Vector3.BACK, &"yard", true)
		)
	await _frames(level, 90)
	assert_int(howls.size()).is_equal(1)
	assert_int(howls[0].creature_id).is_equal(alpha.id)
	for wolf: CreatureState in wolves:
		level.session.roster.hit(wolf.id, 500.0, Vector3.FORWARD, 0.0, level.player.eye())
	await _frames(level, 30)
	assert_str(String(level.session.roster.brain_of(alpha.id).state_name)).is_not_equal("flee")
	assert_bool(alpha.pack.fleeing).is_false()
