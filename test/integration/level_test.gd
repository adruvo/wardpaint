extends GdUnitTestSuite
## Level 1 in the real level scene: the world it builds, pickups, the gate that needs the
## sun ward, the locked lodge door, the checkpoint, the time trial restart in place.

const LEVEL: String = "res://content/levels/last_lantern.json"

var _dir: String


func before() -> void:
	_dir = create_temp_dir("level")
	DevTools.force_automated = true


func after() -> void:
	DevTools.force_automated = false
	LevelLaunch.start(LevelLaunch.FIRST_LEVEL, LevelLaunch.Mode.NEW)


func before_test() -> void:
	Settings.use_path(_dir.path_join("settings.cfg"))
	Settings.set_language("en")
	Save.use_path(_dir.path_join("save.json"))
	Save.data["run"] = {}
	LevelLaunch.start(LEVEL, LevelLaunch.Mode.NEW)


func _start(mode: LevelLaunch.Mode = LevelLaunch.Mode.NEW) -> GdUnitSceneRunner:
	LevelLaunch.start(LEVEL, mode)
	var runner: GdUnitSceneRunner = scene_runner(LevelLaunch.SCENE)
	await runner.simulate_frames(3)
	return runner


func _level(runner: GdUnitSceneRunner) -> LevelRunner:
	return runner.scene() as LevelRunner


## Puts the player at a ground point and lets physics see the overlap.
func _stand(runner: GdUnitSceneRunner, x: float, z: float) -> void:
	var level: LevelRunner = _level(runner)
	level.player.teleport(Vector3(x, level.world.terrain.height_at(x, z) + 0.6, z))
	await runner.simulate_frames(20)


func test_the_level_builds_its_world_and_views() -> void:
	var runner: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(runner)
	var world: LevelWorld = level.world
	assert_int(world.pickups.size()).is_equal(level.data.items("pickups").size())
	assert_bool(world.doors.has(&"lodge_door")).is_true()
	assert_str(String(world.doors[&"lodge_door"].key)).is_equal("iron_key")
	assert_int(world.zones.size()).is_equal(level.data.items("zones").size())
	assert_object(world.smashables[&"pen_boards"]).is_instanceof(Smashable)
	assert_object(world.pickups[&"axe"]).is_instanceof(PickupNode)
	for zone: TriggerZone in world.zones:
		assert_bool(zone.used).is_equal(zone.zone_id == &"move_prompt")
	assert_int(world.navigation.navigation_mesh.get_polygon_count()).is_greater(100)
	assert_object(world.night).is_instanceof(NightEnvironment)
	assert_object(level.find_child("*", true, false)).is_not_null()
	assert_int(level.find_children("*", "FeedbackHub", true, false).size()).is_equal(1)
	assert_int(level.find_children("*", "Hud", true, false).size()).is_equal(1)
	assert_object(level.flow).is_instanceof(LevelFlow)
	assert_object(level.loop).is_instanceof(GameLoop)
	assert_object(level.loop.query).is_instanceof(GodotWorldQuery)
	assert_object(level.sampler).is_instanceof(InputSampler)
	assert_object(level.player).is_instanceof(PlayerBody)
	assert_int(level.find_children("*", "LevelViews", true, false).size()).is_equal(1)
	var start: Vector3 = world.spawn_of(&"start")[0]
	assert_float(level.player.global_position.distance_to(start)).is_less(0.5)


func test_walking_onto_the_axe_takes_it_and_prompts_the_attack() -> void:
	var runner: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(runner)
	var prompts: Array[String] = []
	level.flow.prompt.connect(func(key: String, _action: StringName) -> void: prompts.append(key))
	await _stand(runner, 0.6, 52.0)
	assert_bool(level.session.player.weapons.has(&"axe")).is_true()
	assert_bool(level.session.run.taken_items.has(&"axe")).is_true()
	assert_bool(level.world.pickups[&"axe"].visible).is_false()
	assert_array(prompts).contains(["PROMPT_ATTACK"])


func test_the_gate_waits_for_the_sun_ward() -> void:
	var runner: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(runner)
	await _stand(runner, 0.0, 34.5)
	assert_bool(level.session.director.is_running(&"gate")).is_false()
	await _stand(runner, 1.7, 39.2)
	assert_bool(level.session.player.wards.has(&"sun")).is_true()
	await _stand(runner, 0.0, 34.5)
	assert_bool(level.session.director.is_running(&"gate")).is_true()


func test_the_lodge_door_opens_only_with_the_iron_key() -> void:
	var runner: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(runner)
	var door: DoorNode = level.world.doors[&"lodge_door"]
	var locked: Array[Vector3] = []
	level.flow.door_locked.connect(func(where: Vector3) -> void: locked.append(where))
	var front: Vector3 = Vector3(5.2, level.world.terrain.height_at(5.2, 8.0) + 1.6, 8.0)
	level.flow.use(front)
	assert_int(locked.size()).is_equal(1)
	assert_bool(door.is_open).is_false()
	await _stand(runner, -14.5, 15.5)
	assert_bool(level.session.player.keys.has(&"iron_key")).is_true()
	assert_bool(level.session.director.is_running(&"yard")).is_true()
	level.flow.use(front)
	assert_bool(door.is_open).is_true()
	assert_bool(level.session.run.opened_doors.has(&"lodge_door")).is_true()


func test_the_lodge_checkpoint_is_written_to_the_save() -> void:
	var runner: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(runner)
	await _stand(runner, 10.5, 8.0)
	assert_str(String(level.session.run.checkpoint)).is_equal("lodge")
	var saved: Dictionary = LevelLaunch.saved_run()
	assert_str(str(saved.get("checkpoint", ""))).is_equal("lodge")


func test_continue_starts_at_the_saved_checkpoint_with_its_state() -> void:
	var first: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(first)
	await _stand(first, 0.6, 52.0)
	await _stand(first, 10.5, 8.0)
	var runner: GdUnitSceneRunner = await _start(LevelLaunch.Mode.CONTINUE)
	var continued: LevelRunner = _level(runner)
	assert_object(continued).is_not_same(level)
	assert_str(String(continued.session.run.checkpoint)).is_equal("lodge")
	assert_bool(continued.session.player.weapons.has(&"axe")).is_true()
	assert_bool(continued.world.pickups[&"axe"].visible).is_false()
	var spawn: Vector3 = continued.world.spawn_of(&"lodge")[0]
	assert_float(continued.player.global_position.distance_to(spawn)).is_less(0.5)


func test_a_time_trial_restarts_in_place_from_the_pause_menu() -> void:
	var runner: GdUnitSceneRunner = await _start(LevelLaunch.Mode.TIME_TRIAL)
	var level: LevelRunner = _level(runner)
	assert_bool(level.hud.show_clock).is_true()
	var player: PlayerState = level.session.player
	for weapon: StringName in [&"axe", &"shotgun"]:
		assert_bool(player.weapons.has(weapon)).override_failure_message(String(weapon)).is_true()
	assert_bool(player.wards.has(&"sun")).is_true()
	assert_float(player.limewash).is_equal(PlayerState.MAX_LIMEWASH)
	assert_bool(level.world.pickups[&"axe"].visible).is_false()
	await _stand(runner, -14.5, 15.5)
	assert_bool(level.session.player.keys.has(&"iron_key")).is_true()
	runner.simulate_action_pressed(&"pause")
	await runner.simulate_frames(3)
	assert_bool(get_tree().paused).is_true()
	await runner.simulate_frames(3)
	runner.simulate_action_pressed(&"ui_down")
	await runner.simulate_frames(3)
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	assert_str(focused.text if focused != null else "").is_equal("PAUSE_RESTART")
	runner.simulate_action_pressed(&"ui_accept")
	await runner.simulate_frames(6)
	assert_bool(get_tree().paused).is_false()
	assert_bool(level.session.player.keys.has(&"iron_key")).is_false()
	assert_bool(level.world.pickups[&"key"].visible).is_true()
	assert_bool(level.session.player.weapons.has(&"shotgun")).is_true()
	assert_bool(level.session.run.time_trial).is_true()
	var start: Vector3 = level.world.spawn_of(&"start")[0]
	assert_float(level.player.global_position.distance_to(start)).is_less(0.5)


func test_a_shotgun_blast_through_the_real_physics_hurts_a_creature() -> void:
	var runner: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(runner)
	assert_bool(level.session.take_pickup(&"shotgun")).is_true()
	assert_bool(level.session.take_pickup(&"shells")).is_true()
	await _stand(runner, 0.0, 40.5)
	assert_bool(level.session.director.is_running(&"threshold")).is_true()
	var spawned: Array[CreatureBody] = []
	level.loop.creature_spawned.connect(func(body: CreatureBody) -> void: spawned.append(body))
	for frame: int in 120:
		await runner.simulate_frames(1)
		if not level.session.roster.creatures.is_empty():
			break
	assert_bool(level.session.roster.creatures.is_empty()).is_false()
	var creature: CreatureState = level.session.roster.creatures[0]
	runner.simulate_action_pressed(&"weapon_3")
	await runner.simulate_frames(30)
	assert_str(String(level.session.weapons.current)).is_equal("shotgun")
	var direction: Vector3 = (creature.core() - level.player.eye()).normalized()
	level.sampler.set_look(atan2(-direction.x, -direction.z), asin(direction.y))
	await runner.simulate_frames(1)
	runner.simulate_action_pressed(&"fire")
	await runner.simulate_frames(3)
	assert_float(creature.health).is_less(creature.def.health)


## The nail crank's nails fly as sim projectiles against the real colliders, through the
## view's muzzle and the combat feedback, and hurt the first creature on their path.
func test_nails_from_the_crank_through_the_real_physics_hurt_a_creature() -> void:
	var runner: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(runner)
	assert_int(level.find_children("*", "CombatFeedback", true, false).size()).is_equal(1)
	assert_bool(level.session.take_pickup(&"nail_crank")).is_true()
	await _stand(runner, 0.0, 40.5)
	var shots: Array[ProjectileEvent] = []
	level.loop.projectile_happened.connect(
		func(event: ProjectileEvent) -> void: shots.append(event)
	)
	for frame: int in 120:
		await runner.simulate_frames(1)
		if not level.session.roster.creatures.is_empty():
			break
	var creature: CreatureState = level.session.roster.creatures[0]
	await runner.simulate_frames(40)
	assert_str(String(level.session.weapons.current)).is_equal("nail_crank")
	var direction: Vector3 = (creature.core() - level.player.eye()).normalized()
	level.sampler.set_look(atan2(-direction.x, -direction.z), asin(direction.y))
	runner.simulate_action_press(&"fire")
	await runner.simulate_frames(24)
	runner.simulate_action_release(&"fire")
	await runner.simulate_frames(3)
	assert_float(creature.health).is_less(creature.def.health)
	var hits: Array[ProjectileEvent] = shots.filter(
		func(event: ProjectileEvent) -> bool: return event.kind == ProjectileEvent.Kind.HIT_CREATURE
	)
	assert_bool(hits.is_empty()).is_false()
	assert_int(level.session.player.ammo_of(&"nails")).is_less(60)


func test_an_axe_swing_breaks_the_pen_boards() -> void:
	var runner: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(runner)
	var boards: Smashable = level.world.smashables[&"pen_boards"]
	var broken: Array[Vector3] = []
	level.flow.board_broken.connect(func(where: Vector3) -> void: broken.append(where))
	await _stand(runner, -1.9, 55.0)
	assert_bool(level.session.take_pickup(&"axe")).is_true()
	await runner.simulate_frames(30)
	level.sampler.set_look(PI * 0.5, -0.15)
	runner.simulate_action_pressed(&"fire")
	await runner.simulate_frames(40)
	assert_bool(boards.broken).override_failure_message("the CombatResolver swing missed").is_true()
	assert_int(broken.size()).is_equal(1)


func test_the_player_cannot_walk_into_a_creature() -> void:
	var runner: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(runner)
	await _stand(runner, 0.0, 56.0)
	var at: Vector3 = Vector3(0.0, level.world.terrain.height_at(0.0, 53.0) + 0.05, 53.0)
	var creature: CreatureState = level.loop.spawn(&"bubak", at, Vector3.BACK)
	await runner.simulate_frames(5)
	level.sampler.set_look(0.0, 0.0)
	runner.simulate_action_press(&"move_up")
	var touching: float = creature.def.radius + level.player.motor.def.radius
	var closest: float = INF
	for frame: int in 150:
		await runner.simulate_frames(1)
		var gap: Vector3 = level.player.global_position - creature.position
		closest = minf(closest, Vector2(gap.x, gap.z).length())
	runner.simulate_action_release(&"move_up")
	assert_float(closest).is_greater(touching * 0.9)


func test_the_upper_gate_opens_only_with_the_mill_key() -> void:
	var runner: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(runner)
	var gate: DoorNode = level.world.doors[&"upper_gate"]
	var front: Vector3 = Vector3(46.0, level.world.terrain.height_at(46.0, -23.7) + 1.6, -23.7)
	level.flow.use(front)
	assert_bool(gate.is_open).is_false()
	await _stand(runner, -13.4, -105.5)
	assert_bool(level.session.player.keys.has(&"mill_key")).is_true()
	assert_bool(level.session.director.is_running(&"mill")).is_true()
	level.flow.use(front)
	assert_bool(gate.is_open).is_true()


func test_the_hive_nook_is_a_secret_and_the_mill_door_a_checkpoint() -> void:
	var runner: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(runner)
	await _stand(runner, 27.5, -61.5)
	assert_bool(level.session.run.secrets.has(&"hive")).is_true()
	level.session.director.mark_finished(&"lane")
	await _stand(runner, -8.5, -104.6)
	assert_str(String(level.session.run.checkpoint)).is_equal("mill")


func test_creatures_path_into_the_lodge_only_once_its_door_is_open() -> void:
	var runner: GdUnitSceneRunner = await _start()
	var level: LevelRunner = _level(runner)
	var map: RID = level.get_world_3d().navigation_map
	var outside: Vector3 = Vector3(3.0, level.world.terrain.height_at(3.0, 8.0), 8.0)
	var inside: Vector3 = Vector3(10.0, level.world.terrain.height_at(10.0, 7.0) + 0.1, 7.0)
	var shut: PackedVector3Array = PackedVector3Array()
	for frame: int in 120:
		shut = NavigationServer3D.map_get_path(map, outside, inside, true)
		if not shut.is_empty():
			break
		await runner.simulate_frames(1)
	assert_bool(shut.is_empty()).is_false()
	assert_float(shut[shut.size() - 1].distance_to(inside)).is_greater(1.5)
	level.world.doors[&"lodge_door"].open(true)
	var open: PackedVector3Array = await _path_settled(runner, map, outside, inside, false)
	assert_float(open[open.size() - 1].distance_to(inside)).is_less(1.0)
	level.world.doors[&"lodge_door"].close_instant()
	var again: PackedVector3Array = await _path_settled(runner, map, outside, inside, true)
	assert_float(again[again.size() - 1].distance_to(inside)).is_greater(1.5)


## The path once the map has taken in a change (links sync on a later physics frame).
func _path_settled(
	runner: GdUnitSceneRunner, map: RID, from: Vector3, to: Vector3, blocked: bool
) -> PackedVector3Array:
	var path: PackedVector3Array = PackedVector3Array()
	for frame: int in 60:
		await runner.simulate_frames(1)
		path = NavigationServer3D.map_get_path(map, from, to, true)
		if not path.is_empty() and (path[path.size() - 1].distance_to(to) > 1.5) == blocked:
			break
	return path
