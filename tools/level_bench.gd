extends Node
## Level bench (docs/testing.md): level 1 at a quality preset, the player in the pasture
## (the busiest arena) with 24 creatures alive and alerted around them at all times, the
## camera turning a full circle and the shotgun firing, 60 s measured after a warm-up. The
## player cannot die.
## Prints average, p95, p99 and worst frame time, CPU and GPU render time, draw calls,
## primitives, memory and VRAM, and writes every frame to out/bench/<quality>.csv.
##
## Run: tools\level_bench.cmd [deck|low|medium|high|ultra] [WxH]

const SETTINGS_PATH: String = "user://bench_settings.cfg"
const SAVE_PATH: String = "user://bench_save.json"
const CSV_PATH: String = "res://out/bench/%s.csv"
const CENTER: Vector3 = Vector3(0.0, 0.0, -30.0)
const CREATURES: int = 24
const WARMUP_SECONDS: float = 5.0
const MEASURED_SECONDS: float = 60.0
const TURN_SECONDS: float = 20.0
const FIRE_EVERY: float = 0.9
const QUALITY_NAMES: Array[String] = ["low", "deck", "medium", "high", "ultra"]
const DRAWS: Performance.Monitor = Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME

## Quality preset from --level-bench=NAME.
var argument: String = "deck"

var _runner: LevelRunner
var _time: float = 0.0
var _fire_clock: float = 0.0
var _rows: PackedStringArray = PackedStringArray()
var _frame_ms: PackedFloat64Array = PackedFloat64Array()
var _cpu_ms: PackedFloat64Array = PackedFloat64Array()
var _gpu_ms: PackedFloat64Array = PackedFloat64Array()
var _last_usec: int = 0
var _spawned: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var quality: int = QUALITY_NAMES.find(argument)
	if quality < 0:
		push_error("BENCH: unknown quality %s, use one of %s" % [argument, QUALITY_NAMES])
		get_tree().quit(2)
		return
	for path: String in [SETTINGS_PATH, SAVE_PATH, SAVE_PATH + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	Settings.use_path(SETTINGS_PATH)
	Save.use_path(SAVE_PATH)
	Settings.set_option(&"quality", quality)
	Settings.set_vsync(false)
	Engine.max_fps = 0
	LevelLaunch.start(LevelLaunch.FIRST_LEVEL, LevelLaunch.Mode.NEW)
	get_tree().change_scene_to_file(LevelLaunch.SCENE)
	await get_tree().process_frame
	await get_tree().process_frame
	_runner = get_tree().current_scene as LevelRunner
	if _runner == null or _runner.data == null:
		push_error("BENCH: the level did not start")
		get_tree().quit(1)
		return
	_arm()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_last_usec = Time.get_ticks_usec()


func _arm() -> void:
	var ground: float = _runner.world.terrain.height_at(CENTER.x, CENTER.z)
	_runner.player.teleport(Vector3(CENTER.x, ground + 0.1, CENTER.z))
	var player: PlayerState = _runner.session.player
	player.give_weapon(&"shotgun")
	player.add_ammo(&"shells", 200)
	_tap(&"weapon_3")
	_top_up()


## Keeps CREATURES alive in a ring around the player: the shotgun kills them, and the
## arena must stay at its busiest. Wolves come in packs of six.
func _top_up() -> void:
	var alive: int = 0
	for creature: CreatureState in _runner.session.roster.creatures:
		if creature.is_alive() and not creature.fled:
			alive += 1
	for missing: int in CREATURES - alive:
		var index: int = _spawned
		_spawned += 1
		var angle: float = TAU * float(index) / float(CREATURES)
		var where: Vector3 = (
			CENTER + Vector3(cos(angle), 0.0, sin(angle)) * (12.0 + index % 3 * 4.0)
		)
		where.y = _runner.world.terrain.height_at(where.x, where.z) + 0.05
		var kind: StringName = _kind_for(index)
		var pack: StringName = StringName("bench_%d" % (index / 12)) if _packs(kind) else &""
		_runner.loop.spawn(kind, where, CENTER - where, pack, true)


## The creature kind of the index-th spawn: wolves and bubáks in turn.
func _kind_for(index: int) -> StringName:
	return &"wolf" if index % 2 == 0 else &"bubak"


func _packs(kind: StringName) -> bool:
	return kind == &"wolf"


## The scene name in the report and the csv file name.
func _scene() -> String:
	return "level 1 pasture"


func _csv_name() -> String:
	return argument


func _process(delta: float) -> void:
	if _runner == null:
		return
	_time += delta
	_runner.session.player.health = PlayerState.MAX_HEALTH
	_top_up()
	_runner.sampler.set_look(TAU * _time / TURN_SECONDS, -0.08)
	_fire_clock += delta
	if _fire_clock >= FIRE_EVERY:
		_fire_clock = 0.0
		_tap(&"fire")
	var now: int = Time.get_ticks_usec()
	var frame: float = float(now - _last_usec) / 1000.0
	_last_usec = now
	if _time < WARMUP_SECONDS:
		return
	_sample(frame)
	if _time >= WARMUP_SECONDS + MEASURED_SECONDS:
		_report()
		_runner = null
		get_tree().quit(0)


func _sample(frame: float) -> void:
	var viewport: RID = get_viewport().get_viewport_rid()
	var cpu: float = RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	var gpu: float = RenderingServer.viewport_get_measured_render_time_gpu(viewport)
	_frame_ms.append(frame)
	_cpu_ms.append(cpu)
	_gpu_ms.append(gpu)
	_rows.append(
		(
			"%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%d,%d"
			% [
				_time - WARMUP_SECONDS,
				frame,
				cpu,
				gpu,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				_monitor(DRAWS),
				_runner.loop.bodies().size()
			]
		)
	)


func _report() -> void:
	var size: Vector2i = DisplayServer.window_get_size()
	var sorted: Array[float] = []
	sorted.assign(Array(_frame_ms))
	sorted.sort()
	print(
		(
			"BENCH %s, %d creatures, quality %s, %dx%d"
			% [_scene(), CREATURES, argument, size.x, size.y]
		)
	)
	print(
		(
			"BENCH frame ms: avg=%.2f p95=%.2f p99=%.2f worst=%.2f (frames %d)"
			% [
				_average(_frame_ms),
				_at(sorted, 0.95),
				_at(sorted, 0.99),
				sorted.back(),
				sorted.size()
			]
		)
	)
	print("BENCH render ms: cpu avg=%.2f gpu avg=%.2f" % [_average(_cpu_ms), _average(_gpu_ms)])
	print(
		(
			"BENCH draw calls=%d primitives=%d static mem=%.0f MB vram=%.0f MB"
			% [
				_monitor(DRAWS),
				_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			]
		)
	)
	var path: String = ProjectSettings.globalize_path(CSV_PATH % _csv_name())
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("BENCH: cannot write %s (%s)" % [path, FileAccess.get_open_error()])
		return
	file.store_line("seconds,frame_ms,cpu_ms,gpu_ms,process_ms,physics_ms,draw_calls,creatures")
	file.store_string("\n".join(_rows) + "\n")
	print("BENCH csv: %s" % path)


static func _average(values: PackedFloat64Array) -> float:
	var total: float = 0.0
	for value: float in values:
		total += value
	return total / maxf(float(values.size()), 1.0)


static func _at(sorted: Array[float], share: float) -> float:
	return sorted[mini(int(float(sorted.size()) * share), sorted.size() - 1)]


static func _monitor(monitor: Performance.Monitor) -> int:
	return int(Performance.get_monitor(monitor))


static func _tap(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	var release: InputEventAction = InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event.call_deferred(release)
