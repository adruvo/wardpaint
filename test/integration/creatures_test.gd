extends GdUnitTestSuite
## The mora and the vodník in the proving yard with the real physics, bodies, views and
## feedback: a revolver shot on a soul pot opens it and staggers him, the mora comes out of
## her keyhole, pins the player and is thrown off by a shot, and her body climbs a wall in
## her way and goes over it.

const LEVEL: String = "res://content/levels/arena.json"
const DT: float = 1.0 / 60.0

var _dir: String


func before() -> void:
	_dir = create_temp_dir("creatures")
	DevTools.force_automated = true


func after() -> void:
	DevTools.force_automated = false
	LevelLaunch.start(LevelLaunch.FIRST_LEVEL, LevelLaunch.Mode.NEW)


func before_test() -> void:
	Settings.use_path(_dir.path_join("settings.cfg"))
	Settings.set_language("en")
	Save.use_path(_dir.path_join("save.json"))
	Save.data["run"] = {}


func _start() -> GdUnitSceneRunner:
	LevelLaunch.start(LEVEL, LevelLaunch.Mode.NEW)
	var runner: GdUnitSceneRunner = scene_runner(LevelLaunch.SCENE)
	await runner.simulate_frames(3)
	return runner


func _ground(level: LevelRunner, x: float, z: float) -> Vector3:
	return Vector3(x, level.world.terrain.height_at(x, z), z)


func _stand(runner: GdUnitSceneRunner, level: LevelRunner, x: float, z: float) -> void:
	level.player.teleport(_ground(level, x, z) + Vector3.UP * 0.6)
	await runner.simulate_frames(10)


func _look_at(level: LevelRunner, point: Vector3) -> void:
	var direction: Vector3 = (point - level.player.eye()).normalized()
	level.sampler.set_look(atan2(-direction.x, -direction.z), asin(direction.y))


func test_a_revolver_shot_on_a_soul_pot_opens_it_and_staggers_the_vodnik() -> void:
	var runner: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(runner)
	assert_bool(level.session.take_pickup(&"revolver")).is_true()
	assert_bool(level.session.take_pickup(&"bullets")).is_true()
	await _stand(runner, level, 0.0, 27.0)
	runner.simulate_action_pressed(&"weapon_2")
	await runner.simulate_frames(40)
	assert_str(String(level.session.weapons.current)).is_equal("revolver")
	var vodnik: CreatureState = level.loop.spawn(&"vodnik", _ground(level, 0.0, 21.0), Vector3.BACK)
	var events: Array[CreatureEvent] = []
	level.loop.creature_happened.connect(func(event: CreatureEvent) -> void: events.append(event))
	var body: CreatureBody = level.loop.body_of(vodnik.id)
	assert_int(body.find_children("*", "VodnikLook", true, false).size()).is_equal(1)
	await runner.simulate_frames(2)
	_look_at(level, vodnik.local_point(vodnik.def.pot_offsets[1]))
	await runner.simulate_frames(1)
	runner.simulate_action_pressed(&"fire")
	await runner.simulate_frames(3)
	(
		assert_bool(vodnik.pots_closed[1])
		. override_failure_message("the shot missed the pot")
		. is_false()
	)
	var opened: Array[CreatureEvent] = events.filter(
		func(event: CreatureEvent) -> bool: return event.kind == CreatureEvent.Kind.POT_OPENED
	)
	assert_int(opened.size()).is_equal(1)
	assert_float(vodnik.stagger_left).is_greater(0.0)
	var revolver: WeaponDef = level.session.weapons.defs[&"revolver"]
	var dealt: float = vodnik.def.health - vodnik.health
	assert_float(dealt).is_greater(revolver.damage * 1.5)
	await runner.simulate_frames(5)
	assert_str(String(level.loop.session.roster.brain_of(vodnik.id).state_name)).is_equal("stagger")


func test_the_mora_comes_out_pins_the_player_and_a_shot_throws_her_off() -> void:
	var runner: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(runner)
	assert_bool(level.session.take_pickup(&"shotgun")).is_true()
	assert_bool(level.session.take_pickup(&"shells")).is_true()
	await _stand(runner, level, -4.0, 26.0)
	var mora: CreatureState = level.loop.spawn(&"mora", _ground(level, -4.0, 22.0), Vector3.BACK)
	var body: CreatureBody = level.loop.body_of(mora.id)
	assert_object(body).is_instanceof(ClimbingBody)
	assert_int(body.find_children("*", "MoraVeil", true, false).size()).is_equal(1)
	var hub: FeedbackHub = level.find_children("*", "FeedbackHub", true, false)[0]
	assert_object(hub.creature_cues).is_instanceof(CreatureCues)
	runner.simulate_action_pressed(&"weapon_3")
	var pinned: bool = false
	for frame: int in 600:
		await runner.simulate_frames(1)
		if level.player.motor.held:
			pinned = true
			break
	assert_bool(pinned).override_failure_message("the mora never pinned the player").is_true()
	var before: float = level.session.player.health
	await runner.simulate_frames(30)
	assert_float(level.session.player.health).is_less(before)
	assert_bool(level.player.motor.held).is_true()
	_look_at(level, body.global_position + Vector3.UP * mora.def.radius)
	await runner.simulate_frames(1)
	runner.simulate_action_pressed(&"fire")
	await runner.simulate_frames(6)
	assert_float(mora.health).is_less(mora.def.health)
	assert_bool(level.player.motor.held).is_false()
	assert_str(String(level.session.roster.brain_of(mora.id).state_name)).is_not_equal("pin")


func test_the_mora_climbs_a_wall_in_her_way_and_goes_over_it() -> void:
	var world: Node3D = auto_free(Node3D.new())
	get_tree().root.add_child(world)
	_box(world, Vector3(0, -0.5, 0), Vector3(30, 1, 30))
	_box(world, Vector3(0, 0.6, -3), Vector3(6, 1.2, 0.3))
	var def: CreatureDef = load("res://content/creatures/mora.tres")
	var state: CreatureState = CreatureState.new(def, 1, Vector3(0, 0.05, 0))
	state.facing = Vector3.FORWARD
	var brain: Brain = Brain.new(state)
	var body: ClimbingBody = ClimbingBody.new()
	world.add_child(body)
	var model: PackedScene = load(def.scene)
	body.setup(state, brain, model)
	brain.intent.go(Vector3(0, 0, -8), def.walk_speed, &"move", true)
	var climbed: bool = false
	var highest: float = 0.0
	for frame: int in 300:
		await get_tree().physics_frame
		body.advance(DT)
		climbed = climbed or state.on_wall
		highest = maxf(highest, state.position.y)
	assert_bool(climbed).is_true()
	assert_float(highest).is_greater(1.0)
	assert_float(state.position.z).is_less(-4.0)
	assert_bool(state.on_wall).is_false()


func _box(parent: Node3D, centre: Vector3, size: Vector3) -> void:
	var solid: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	solid.add_child(shape)
	solid.position = centre
	parent.add_child(solid)


func _level(runner: GdUnitSceneRunner) -> LevelRunner:
	return runner.scene() as LevelRunner
