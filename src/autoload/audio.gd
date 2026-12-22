extends Node
## Plays sounds through pooled players on the SFX and UI buses and one music player.
## Buttons get hover and click sounds automatically. No game rules here.

const SFX_PLAYERS: int = 8
const UI_PLAYERS: int = 4
const MUSIC_FADE_SECONDS: float = 0.6
const UI_SOUND_PATH: String = "res://assets/audio/sfx/%s.wav"
const UI_SOUNDS: Array[StringName] = [
	&"ui_hover",
	&"ui_click",
	&"ui_confirm",
	&"ui_back",
	&"ui_error",
	&"results_tick",
	&"results_stamp",
]

var _streams: Dictionary[StringName, AudioStream] = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _ui_players: Array[AudioStreamPlayer] = []
var _next_sfx: int = 0
var _next_ui: int = 0
var _music: AudioStreamPlayer
var _ui_quiet_until_msec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(&"Music")
	_ensure_bus(&"SFX")
	_ensure_bus(&"UI")
	for index: int in SFX_PLAYERS:
		_sfx_players.append(_make_player(&"SFX"))
	for index: int in UI_PLAYERS:
		_ui_players.append(_make_player(&"UI"))
	_music = _make_player(&"Music")
	# Interface sounds from art/audio (the level's world sounds go through AudioCues).
	for sound: StringName in UI_SOUNDS:
		var stream: AudioStream = load(UI_SOUND_PATH % sound)
		if stream == null:
			push_error("Missing interface sound %s" % sound)
			continue
		register(sound, stream)
	get_tree().node_added.connect(_on_node_added)


func register(sound: StringName, stream: AudioStream) -> void:
	_streams[sound] = stream


func has_sound(sound: StringName) -> bool:
	return _streams.has(sound)


func play_sfx(sound: StringName, pitch_variation: float = 0.0) -> void:
	_next_sfx = _play(_sfx_players, _next_sfx, sound, pitch_variation)


func play_ui(sound: StringName) -> void:
	if Time.get_ticks_msec() < _ui_quiet_until_msec:
		return
	_next_ui = _play(_ui_players, _next_ui, sound, 0.0)


## Silences UI sounds briefly, used when a screen moves focus by itself.
func quiet_ui(seconds: float = 0.15) -> void:
	_ui_quiet_until_msec = Time.get_ticks_msec() + int(seconds * 1000.0)


func play_music(stream: AudioStream) -> void:
	if _music.stream == stream and _music.playing:
		return
	_music.stream = stream
	_music.volume_db = -40.0
	_music.play()
	create_tween().tween_property(_music, "volume_db", 0.0, MUSIC_FADE_SECONDS)


func stop_music() -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_music, "volume_db", -40.0, MUSIC_FADE_SECONDS)
	tween.tween_callback(_music.stop)


func _play(
	players: Array[AudioStreamPlayer], next: int, sound: StringName, pitch_variation: float
) -> int:
	if not _streams.has(sound):
		push_warning("Unknown sound: %s" % sound)
		return next
	var player: AudioStreamPlayer = players[next]
	player.stream = _streams[sound]
	player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	player.play()
	return (next + 1) % players.size()


func _make_player(bus: StringName) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


func _ensure_bus(bus: StringName) -> void:
	if AudioServer.get_bus_index(bus) >= 0:
		return
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus)
	AudioServer.set_bus_send(index, &"Master")


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var button: BaseButton = node
		button.focus_entered.connect(play_ui.bind(&"ui_hover"))
		button.mouse_entered.connect(play_ui.bind(&"ui_hover"))
		button.pressed.connect(play_ui.bind(&"ui_click"))
