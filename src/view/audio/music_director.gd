class_name MusicDirector
extends Node
## Three music layers of the same length and tempo play in sync; their volumes follow the
## combat intensity of the encounter director (docs/gdd.md, "Audio"): explore always,
## tension from a little intensity, fight when the arena is busy.

const LAYERS: Array[String] = [
	"res://assets/audio/music/music_explore.ogg",
	"res://assets/audio/music/music_tension.ogg",
	"res://assets/audio/music/music_fight.ogg",
]
const SILENT_DB: float = -60.0
const FADE_PER_SECOND: float = 1.6

var intensity: float = 0.0

var _players: Array[AudioStreamPlayer] = []
var _levels: Array[float] = [1.0, 0.0, 0.0]


func _ready() -> void:
	for path: String in LAYERS:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = &"Music"
		var stream: AudioStream = load(path)
		if stream == null:
			push_error("Missing music layer %s" % path)
		player.stream = stream
		player.volume_db = SILENT_DB
		add_child(player)
		_players.append(player)


func start() -> void:
	for player: AudioStreamPlayer in _players:
		if player.stream != null:
			player.play(0.0)


func stop() -> void:
	for player: AudioStreamPlayer in _players:
		player.stop()


## Volume share of each layer for an intensity, 0 to 1 each.
static func mix_for(amount: float) -> Array[float]:
	var tension: float = clampf((amount - 0.1) / 0.3, 0.0, 1.0)
	var fight: float = clampf((amount - 0.45) / 0.3, 0.0, 1.0)
	return [1.0 - fight * 0.4, tension, fight]


func _process(delta: float) -> void:
	var target: Array[float] = mix_for(intensity)
	for index: int in _players.size():
		_levels[index] = move_toward(_levels[index], target[index], FADE_PER_SECOND * delta)
		_players[index].volume_db = linear_to_db(maxf(_levels[index], 0.001))
	_keep_in_sync()


func _keep_in_sync() -> void:
	if _players.is_empty() or not _players[0].playing:
		return
	var lead: float = _players[0].get_playback_position()
	for index: int in range(1, _players.size()):
		var player: AudioStreamPlayer = _players[index]
		if player.playing and absf(player.get_playback_position() - lead) > 0.08:
			player.seek(lead)
