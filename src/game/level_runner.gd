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

var _markers: Dictionary[StringName, Vector3] = {}
var _checkpoint: Dictionary = {}
var _views: LevelViews
var _menus: CanvasLayer
var _ghost: GhostFigure
var _recording: GhostTrack


func _ready() -> void:
	data = LevelData.load_file(LevelLaunch.level_path)
	if data == null:
		SceneRouter.go_to_menu()
		return
	time_trial = LevelLaunch.mode == LevelLaunch.Mode.TIME_TRIAL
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
	else:
		_spawn_at(&"start")
		_checkpoint = session.run.checkpoint_data(session.player)
	if time_trial:
		_start_time_trial()


func _physics_process(dt: float) -> void:
	if _recording != null and state == State.PLAYING:
		var weapon: WeaponDef = session.weapons.current_def()
		var slot: int = weapon.slot if weapon != null else 0
		_recording.record(dt, player.global_position, sampler.yaw, slot)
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
	Save.save_game()
	SceneRouter.go_to_menu()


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


func _start_time_trial() -> void:
	loop.clear_creatures()
	_views.clear_wards()
	session.reset(LevelLaunch.TIME_TRIAL_SEED)
	flow.arm_time_trial()
	flow.reset_all()
	_spawn_at(&"start")
	_recording = GhostTrack.new()
	if _ghost == null:
		_ghost = GhostFigure.new()
		_ghost.viewer = rig
		add_child(_ghost)
	_ghost.track = GhostFigure.load_best(data.id)
	_ghost.time = 0.0
	state = State.PLAYING
	sampler.active = true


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
	var levels: Dictionary = Save.data.get("levels", {})
	var stored: Dictionary = levels.get(String(data.id), {})
	var new_best: bool = LevelRecord.is_new_best(stored, session.run)
	var par_ms: int = int(LevelData.num(data.root, "par_seconds", 0.0) * 1000.0)
	var record: Dictionary = LevelRecord.merged(stored, session.run, par_ms, SECRET_TOTAL)
	levels[String(data.id)] = record
	Save.data["levels"] = levels
	if not time_trial:
		Save.data["run"] = {}
	if time_trial and new_best and _recording != null:
		GhostFigure.save_best(data.id, _recording)
	Save.save_game()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var card: ResultsCard = _views.results(session.run, par_ms, new_best, record)
	card.continue_requested.connect(_quit_to_menu)
	card.retry_requested.connect(_retry)
	_menus.add_child(card)


func _retry() -> void:
	if time_trial:
		for child: Node in _menus.get_children():
			child.queue_free()
		_capture_mouse()
		_start_time_trial()
		return
	LevelLaunch.start(LevelLaunch.level_path, LevelLaunch.Mode.NEW)
	SceneRouter.go_to(LevelLaunch.SCENE)
