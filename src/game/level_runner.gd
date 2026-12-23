class_name LevelRunner
extends Node3D
## One level from the start (or its checkpoint) to the results card: builds the world,
## puts the player, the rules and the view together, and runs the flow around them:
## pause, death and restart from the checkpoint, the exit, records and the time trial.

enum State { PLAYING, PAUSED, DEAD, FINISHED }

const DEATH_SECONDS: float = 1.4
const SECRET_TOTAL: int = 3

var data: LevelData
var world: LevelWorld
var session: Session
var loop: GameLoop
var flow: LevelFlow
var player: PlayerBody
var sampler: InputSampler
var rig: CameraRig
var hud: Hud
var state: State = State.PLAYING
var time_trial: bool = false
## The campaign of this build: where Continue on the results card leads.
var campaign: Campaign
## Changes the scene (SceneRouter.go_to); tests put a recorder here, because a test scene
## must not be replaced.
var change_scene: Callable = SceneRouter.go_to

var _markers: Dictionary[StringName, Vector3] = {}
var _checkpoint: Dictionary = {}
var _views: LevelViews
var _menus: CanvasLayer
var _ghost: GhostFigure
var _recording: GhostTrack
var _ghost_flags: int = 0
var _tally: RunTally
var _achievements: AchievementService


func _ready() -> void:
	data = LevelData.load_file(LevelLaunch.level_path)
	if data == null:
		SceneRouter.go_to_menu()
		return
	time_trial = LevelLaunch.mode == LevelLaunch.Mode.TIME_TRIAL
	campaign = CampaignFlow.current()
	world = LevelBuilder.new().build(data)
	add_child(world)
	world.bake_navigation()
	for marker: StringName in data.markers():
		var at: Vector3 = data.markers()[marker]
		_markers[marker] = Vector3(at.x, world.terrain.surface_at(at.x, at.z) + 0.05, at.z)
	session = Session.new(data.id, LevelLaunch.TIME_TRIAL_SEED if time_trial else randi(), _markers)
	session.run.time_trial = time_trial
	session.perches = _perches()
	var level: int = DifficultyDef.Level.SHEPHERD if time_trial else LevelLaunch.difficulty
	session.apply_difficulty(Difficulty.by_level(level as DifficultyDef.Level))
	var creatures: Node3D = Node3D.new()
	creatures.name = "Creatures"
	add_child(creatures)
	player = PlayerBody.new()
	player.name = "Player"
	add_child(player)
	sampler = InputSampler.new()
	add_child(sampler)
	loop = GameLoop.new()
	add_child(loop)
	loop.setup(session, player, sampler, creatures)
	rig = CameraRig.new()
	add_child(rig)
	rig.follow(player, sampler)
	hud = Hud.new()
	add_child(hud)
	hud.show_clock = time_trial
	flow = LevelFlow.new()
	add_child(flow)
	flow.time_trial = time_trial
	flow.setup(world, session)
	_views = LevelViews.new()
	add_child(_views)
	_views.build(self)
	_menus = CanvasLayer.new()
	_menus.layer = 20
	add_child(_menus)
	loop.creature_happened.connect(_count_kill)
	loop.creature_spawned.connect(func(_body: CreatureBody) -> void: session.run.creatures_met += 1)
	loop.player_died.connect(_on_died)
	_watch_for_ghost()
	_tally = RunTally.new()
	add_child(_tally)
	_tally.bind(loop, flow, session)
	_achievements = AchievementService.new(Platform.backend)
	session.auto_switch = Settings.data.auto_weapon_switch
	Events.setting_changed.connect(_on_setting_changed)
	flow.exit_reached.connect(_finish)
	flow.checkpoint_reached.connect(func(_id: StringName) -> void: _save_checkpoint())
	_begin()
	_capture_mouse()


## The layout's perches ([x, height above the snow, z]: roof ridges, wall tops) in the
## world, for the creatures that leap between them.
func _perches() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for at: Vector3 in LevelData.points(data.root, "perches"):
		result.append(Vector3(at.x, world.terrain.surface_at(at.x, at.z) + at.y, at.z))
	return result


func _begin() -> void:
	var saved: Dictionary = LevelLaunch.saved_run()
	var continuing: bool = LevelLaunch.mode == LevelLaunch.Mode.CONTINUE
	if continuing and str(saved.get("level", "")) == String(data.id):
		_restore(saved)
		LevelLaunch.difficulty = session.difficulty.level
		if RunCarry.at_start(session.run.checkpoint):
			_arm_loadout()
			_checkpoint = session.run.checkpoint_data(session.player)
	else:
		_spawn_at(&"start")
		_arm_loadout()
		_checkpoint = session.run.checkpoint_data(session.player)
	if time_trial:
		_start_time_trial()
	hud.par_ms = data.par_ms() if time_trial else 0
	RichPresence.level(Platform.backend, data.id, data.name_key, time_trial)


func _physics_process(dt: float) -> void:
	if _recording != null and state == State.PLAYING:
		var weapon: WeaponDef = session.weapons.current_def()
		var slot: int = weapon.slot if weapon != null else 0
		var where: Vector3 = player.global_position
		_recording.record(dt, where, sampler.yaw, slot, sampler.pitch, _ghost_flags)
	_ghost_flags = 0
	if state == State.PLAYING and loop.input.use_pressed:
		flow.use(player.eye())


func _unhandled_input(event: InputEvent) -> void:
	if state == State.PLAYING and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_pause()


func _notification(what: int) -> void:
	var focus_lost: bool = what == NOTIFICATION_APPLICATION_FOCUS_OUT
	if focus_lost and state == State.PLAYING and not DevTools.is_automated():
		_pause()


func _pause() -> void:
	state = State.PAUSED
	get_tree().paused = true
	sampler.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var menu: PauseMenu = PauseMenu.new()
	menu.resumed.connect(_resume)
	menu.restart_requested.connect(
		func() -> void:
			menu.queue_free()
			_resume()
			_restart()
	)
	menu.quit_requested.connect(_quit_to_menu)
	menu.difficulty = session.difficulty.level
	menu.allow_difficulty = not time_trial
	menu.difficulty_chosen.connect(set_difficulty)
	_menus.add_child(menu)


## Changes the difficulty mid run (pause menu, bot): everything not spawned yet follows it,
## the run remembers the easiest level played, the checkpoint keeps the new one. A time
## trial always runs on Shepherd (gdd "Time trial"), so its pause menu has no choice.
func set_difficulty(level: int) -> void:
	session.apply_difficulty(Difficulty.by_level(level as DifficultyDef.Level))
	LevelLaunch.difficulty = level
	_checkpoint["difficulty"] = level
	_checkpoint["lowest_difficulty"] = session.run.lowest_difficulty
	Events.toast_requested.emit(tr("DIFFICULTY_CHANGED") % tr(session.difficulty.name_key))


func _resume() -> void:
	get_tree().paused = false
	state = State.PLAYING
	sampler.active = true
	_capture_mouse()


## Mouse look needs a captured cursor; a scripted run (bot, autoplay) leaves the cursor
## free so the real mouse cannot turn the camera under the script.
func _capture_mouse() -> void:
	if not DevTools.is_automated():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _quit_to_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_achievements.settle(_tally.tally, _records(), session.run, false)
	Save.save_game()
	change_scene.call(SceneRouter.MAIN_MENU)


func _on_died() -> void:
	state = State.DEAD
	sampler.active = false
	_views.death_veil(DEATH_SECONDS)
	await get_tree().create_timer(DEATH_SECONDS, false).timeout
	if state == State.DEAD:
		_restart()


## Back to the checkpoint (campaign) or to the start (time trial), without a reload.
func _restart() -> void:
	if time_trial:
		_start_time_trial()
		return
	var deaths: int = session.run.deaths + (1 if state == State.DEAD else 0)
	_restore(_checkpoint)
	session.run.deaths = deaths
	state = State.PLAYING
	sampler.active = true


func _restore(saved: Dictionary) -> void:
	loop.clear_creatures()
	_views.clear_wards()
	session.restore(saved, randi())
	flow.restore()
	_spawn_at(session.run.checkpoint)
	_checkpoint = saved


func _save_checkpoint() -> void:
	session.run.finished_encounters = session.director.finished.duplicate()
	_checkpoint = session.run.checkpoint_data(session.player)
	Save.data["run"] = _checkpoint
	Save.save_game()
	_achievements.settle(_tally.tally, _records(), session.run, false)


func _start_time_trial() -> void:
	loop.clear_creatures()
	_views.clear_wards()
	session.reset(LevelLaunch.TIME_TRIAL_SEED)
	_arm_loadout()
	flow.arm_time_trial()
	flow.reset_all()
	_spawn_at(&"start")
	_recording = GhostTrack.new()
	if _ghost == null:
		_ghost = GhostFigure.new()
		_ghost.viewer = rig
		add_child(_ghost)
	_ghost.track = GhostFigure.load_best(data.id)
	_ghost.run = session.run
	state = State.PLAYING
	sampler.active = true


## The level's least kit (its "loadout") at its start; a carried run keeps the more of each.
func _arm_loadout() -> void:
	data.loadout().apply(session.player)
	session.arm_best()


func _spawn_at(checkpoint: StringName) -> void:
	var spawn: Array = world.spawn_of(checkpoint)
	var at: Vector3 = spawn[0]
	var yaw: float = spawn[1]
	player.teleport(at)
	sampler.set_look(yaw, 0.0)


func _count_kill(event: CreatureEvent) -> void:
	if event.kind == CreatureEvent.Kind.DIED:
		session.run.kills += 1


func _finish() -> void:
	state = State.FINISHED
	sampler.active = false
	session.run.running = false
	session.run.finished_encounters = session.director.finished.duplicate()
	var levels: Dictionary = _records()
	var stored: Dictionary = levels.get(String(data.id), {})
	var new_best: bool = LevelRecord.is_new_best(stored, session.run)
	var par_ms: int = data.par_ms()
	var record: Dictionary = LevelRecord.merged(stored, session.run, par_ms, SECRET_TOTAL)
	levels[String(data.id)] = record
	Save.data["levels"] = levels
	if not time_trial:
		Save.data["run"] = RunCarry.next_run(campaign, session.run, session.player)
		_tally.tally.add(StatTally.LEVELS_FINISHED)
	var beat_ghost: bool = time_trial and new_best and _ghost != null and _ghost.track != null
	if time_trial and new_best and _recording != null:
		GhostFigure.save_best(data.id, _recording)
	Save.save_game()
	_achievements.settle(_tally.tally, levels, session.run, true, beat_ghost)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var card: ResultsCard = _views.results(session.run, par_ms, new_best, record)
	card.continue_requested.connect(_on_continue)
	card.retry_requested.connect(_retry)
	var board: TrialBoard = TrialBoard.new(Platform.backend, data.id) if time_trial else null
	card.board = board
	_menus.add_child(card)
	if (
		board != null
		and not board.submit(session.run.elapsed_ms(), par_ms, session.difficulty.level)
	):
		card.board_refused()


## The level records of the save ("levels").
func _records() -> Dictionary:
	var levels: Variant = Save.data.get("levels", {})
	if levels is Dictionary:
		var records: Dictionary = levels
		return records
	return {}


## The ghost of a new best shows what the painter did: shots and ward strokes.
func _watch_for_ghost() -> void:
	loop.weapon_fired.connect(
		func(event: WeaponEvent, _impacts: Array[HitInfo]) -> void:
			if event.kind == WeaponEvent.Kind.SHOT or event.kind == WeaponEvent.Kind.SWING:
				_ghost_flags |= GhostTrack.FIRED
	)
	loop.ward_happened.connect(
		func(event: WardEvent) -> void:
			if event.kind == WardEvent.Kind.STARTED:
				_ghost_flags |= GhostTrack.PAINTED
	)


func _on_setting_changed(key: StringName) -> void:
	if key == &"auto_weapon_switch" or key == &"":
		session.auto_switch = Settings.data.auto_weapon_switch


## Continue on the results card: the next level of the campaign with the carried run (saved
## at _finish), the demo's end card, or the menu.
func _on_continue() -> void:
	var after: Campaign.After = Campaign.After.MENU if time_trial else campaign.after(data.id)
	if after == Campaign.After.NEXT_LEVEL:
		var next: StringName = campaign.following(data.id)
		LevelLaunch.start(CampaignFlow.path_of(next), LevelLaunch.Mode.CONTINUE)
		change_scene.call(LevelLaunch.SCENE)
	elif after == Campaign.After.DEMO_END:
		for child: Node in _menus.get_children():
			child.queue_free()
		var card: DemoEndCard = DemoEndCard.new()
		card.next_name_key = campaign.name_key_of(campaign.following(data.id))
		card.back_requested.connect(_quit_to_menu)
		_menus.add_child(card)
	else:
		_quit_to_menu()


func _retry() -> void:
	if time_trial:
		for child: Node in _menus.get_children():
			child.queue_free()
		_capture_mouse()
		_start_time_trial()
		return
	LevelLaunch.start(LevelLaunch.level_path, LevelLaunch.Mode.NEW)
	change_scene.call(LevelLaunch.SCENE)
