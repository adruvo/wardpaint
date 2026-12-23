extends SceneTree
## Records the input replays the tests play back (test/fixtures/replays): a scripted run in
## ReplayWorld per style, 1800 ticks (30 s) each. Run after a deliberate rule change makes
## test/unit/input_recorder_test.gd report a replay that no longer meets its hashes, and
## commit the new files with the change.
##
## Run: tools\record_replays.cmd

const OUT: String = "res://test/fixtures/replays/yard_%d.replay"
const TICKS: int = 1800
const STYLES: Array[int] = [0, 1, 2]
const SEED_BASE: int = 4100


func _init() -> void:
	for style: int in STYLES:
		var recorder: InputRecorder = record(style)
		var path: String = OUT % style
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			push_error("Cannot write %s" % path)
			quit(1)
			return
		file.store_buffer(recorder.to_bytes())
		file.close()
		print("Wrote %s (%d ticks, %d hashes)" % [path, TICKS, recorder.hashes.size()])
	quit(0)


static func record(style: int) -> InputRecorder:
	var world: ReplayWorld = ReplayWorld.new(SEED_BASE + style)
	var recorder: InputRecorder = InputRecorder.new(&"replay_yard", SEED_BASE + style)
	for tick: int in TICKS:
		var input: TickInput = ReplayWorld.scripted(tick, style)
		world.step(input)
		recorder.record(input, world.state_hash)
	return recorder
