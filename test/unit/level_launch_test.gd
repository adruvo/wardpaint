extends GdUnitTestSuite
## What starts a level (LevelLaunch), how a run time reads (RunClock) and the time trial
## ghost file (GhostFigure).

var _dir: String


func before() -> void:
	_dir = create_temp_dir("level_launch")


func before_test() -> void:
	Save.use_path(_dir.path_join("save.json"))
	Save.data["run"] = {}
	Save.data["levels"] = {}


func test_there_is_no_saved_run_until_a_checkpoint_writes_one() -> void:
	assert_bool(LevelLaunch.saved_run().is_empty()).is_true()
	Save.data["run"] = {"level": "last_lantern"}
	assert_bool(LevelLaunch.saved_run().is_empty()).is_true()
	Save.data["run"] = {"level": "last_lantern", "checkpoint": "lodge"}
	assert_str(str(LevelLaunch.saved_run().get("checkpoint"))).is_equal("lodge")
	Save.data["run"] = "broken"
	assert_bool(LevelLaunch.saved_run().is_empty()).is_true()


func test_a_level_counts_as_finished_only_with_a_finished_record() -> void:
	assert_bool(LevelLaunch.finished(&"last_lantern")).is_false()
	Save.data["levels"] = {"last_lantern": {"finished": false}}
	assert_bool(LevelLaunch.finished(&"last_lantern")).is_false()
	Save.data["levels"] = {"last_lantern": {"finished": true}}
	assert_bool(LevelLaunch.finished(&"last_lantern")).is_true()


func test_start_sets_the_level_and_mode() -> void:
	LevelLaunch.start("res://content/levels/last_lantern.json", LevelLaunch.Mode.TIME_TRIAL)
	assert_int(LevelLaunch.mode).is_equal(LevelLaunch.Mode.TIME_TRIAL)
	LevelLaunch.start(LevelLaunch.FIRST_LEVEL, LevelLaunch.Mode.NEW)
	assert_str(LevelLaunch.level_path).is_equal(LevelLaunch.FIRST_LEVEL)


func test_run_clock_shows_minutes_seconds_and_hundredths() -> void:
	assert_str(RunClock.format(0)).is_equal("0:00.00")
	assert_str(RunClock.format(83456)).is_equal("1:23.45")
	assert_str(RunClock.format(-5)).is_equal("0:00.00")
	assert_str(RunClock.format(3600000)).is_equal("60:00.00")


func test_a_best_ghost_is_saved_and_loaded_back() -> void:
	var track: GhostTrack = GhostTrack.new()
	for tick: int in 120:
		track.record(1.0 / 60.0, Vector3(tick * 0.1, 0.0, 0.0), 0.5, 1)
	GhostFigure.save_best(&"test_ghost_level", track)
	var loaded: GhostTrack = GhostFigure.load_best(&"test_ghost_level")
	assert_object(loaded).is_not_null()
	assert_int(loaded.sample_count()).is_equal(track.sample_count())
	assert_float(loaded.position_at(1.0).x).is_equal_approx(track.position_at(1.0).x, 0.01)
	DirAccess.remove_absolute(GhostFigure.PATH % &"test_ghost_level")
	assert_object(GhostFigure.load_best(&"test_ghost_level")).is_null()


func test_the_ghost_figure_plays_the_track_and_fades_near_the_viewer() -> void:
	var track: GhostTrack = GhostTrack.new()
	for tick: int in 60:
		track.record(1.0 / 60.0, Vector3(0.0, 0.0, -tick * 0.2), 0.0, 1)
	var end: Vector3 = track.position_at(track.duration())
	var ghost: GhostFigure = auto_free(GhostFigure.new())
	ghost.track = track
	var run: RunState = RunState.new(&"test_ghost_level", true)
	run.elapsed = 100.0
	ghost.run = run
	var viewer: Node3D = auto_free(Node3D.new())
	add_child(viewer)
	viewer.position = end + Vector3(0.0, 0.0, -30.0)
	ghost.viewer = viewer
	add_child(ghost)
	await get_tree().process_frame
	assert_bool(ghost.visible).is_true()
	assert_vector(ghost.global_position).is_equal_approx(end, Vector3.ONE * 0.01)
	viewer.position = end
	await get_tree().process_frame
	assert_bool(ghost.visible).override_failure_message("a ghost never blocks the view").is_false()
