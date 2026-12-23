class_name AudioCues
extends Node3D
## World and player sounds of a level. Names map to files in assets/audio/sfx; a name with
## numbered files (impact_straw_1, impact_straw_2) picks one at random each time. World
## sounds are 3D, the player's own are flat. Creature and world cues that matter raise a
## caption with the direction they came from (docs/gdd.md, "Seeing and reading").

signal caption(key: String, direction: String)

const SFX: String = "res://assets/audio/sfx/%s.wav"
const WORLD_PLAYERS: int = 24
const OWN_PLAYERS: int = 8
const CAPTIONS: Dictionary[StringName, String] = {
	&"wolf_howl": "CAPTION_WOLF_HOWL",
	&"wolf_growl": "CAPTION_WOLF_GROWL",
	&"wolf_windup": "CAPTION_WOLF_SNARL",
	&"wolf_alert": "CAPTION_WOLF_BARK",
	&"bubak_alert": "CAPTION_BUBAK_RASP",
	&"bubak_windup": "CAPTION_BUBAK_INHALE",
	&"bubak_idle": "CAPTION_BUBAK_RUSTLE",
	&"mora_idle": "CAPTION_MORA_WHISPER",
	&"mora_alert": "CAPTION_MORA_HISS",
	&"mora_emerge": "CAPTION_MORA_EMERGE",
	&"mora_windup": "CAPTION_MORA_GATHER",
	&"mora_pin": "CAPTION_MORA_PIN",
	&"vodnik_idle": "CAPTION_VODNIK_DRIP",
	&"vodnik_alert": "CAPTION_VODNIK_BELLOW",
	&"vodnik_windup": "CAPTION_VODNIK_GULP",
	&"vodnik_hook_windup": "CAPTION_VODNIK_HOOK",
	&"vodnik_pot": "CAPTION_VODNIK_POT",
	&"vodnik_douse": "CAPTION_VODNIK_DOUSE",
	&"door_creak": "CAPTION_DOOR",
	&"gate_open": "CAPTION_GATE",
	&"dog_bark_far": "CAPTION_DOG",
	&"ward_burn": "CAPTION_FIRE",
	&"bludicka_idle": "CAPTION_WISP_HUM",
	&"bludicka_alert": "CAPTION_WISP_CHIME",
	&"bludicka_windup": "CAPTION_WISP_GATHER",
	&"striga_idle": "CAPTION_STRIGA_MUTTER",
	&"striga_alert": "CAPTION_STRIGA_HISS",
	&"striga_windup": "CAPTION_STRIGA_CHANT",
	&"striga_leap": "CAPTION_STRIGA_LEAP",
	&"ward_erase": "CAPTION_WARD_ERASE",
	&"alpha_howl": "CAPTION_ALPHA_HOWL",
	&"alpha_alert": "CAPTION_ALPHA_BARK",
	&"alpha_windup": "CAPTION_ALPHA_SNARL",
	&"alpha_idle": "CAPTION_ALPHA_GROWL",
}

var listener: Node3D

var _streams: Dictionary[StringName, Array] = {}
var _world: Array[AudioStreamPlayer3D] = []
var _own: Array[AudioStreamPlayer] = []
var _next_world: int = 0
var _next_own: int = 0


func _ready() -> void:
	for index: int in WORLD_PLAYERS:
		var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		player.bus = &"SFX"
		player.unit_size = 6.0
		player.max_distance = 70.0
		player.attenuation_filter_cutoff_hz = 6000.0
		player.attenuation_filter_db = -12.0
		add_child(player)
		_world.append(player)
	for index: int in OWN_PLAYERS:
		var own: AudioStreamPlayer = AudioStreamPlayer.new()
		own.bus = &"SFX"
		add_child(own)
		_own.append(own)


## A sound at a point in the world. Returns the player for sounds that must be stopped.
func at(
	sound: StringName, where: Vector3, volume_db: float = 0.0, pitch: float = 0.05
) -> AudioStreamPlayer3D:
	var stream: AudioStream = _pick(sound)
	if stream == null:
		return null
	var player: AudioStreamPlayer3D = _world[_next_world]
	_next_world = (_next_world + 1) % _world.size()
	player.stream = stream
	player.global_position = where
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch, pitch)
	player.play()
	_caption(sound, where)
	return player


## A sound of the player's own body or hands, not placed in the world.
func own(sound: StringName, volume_db: float = 0.0, pitch: float = 0.03) -> void:
	var stream: AudioStream = _pick(sound)
	if stream == null:
		return
	var player: AudioStreamPlayer = _own[_next_own]
	_next_own = (_next_own + 1) % _own.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch, pitch)
	player.play()


## A looping bed (wind) on its own player, so short sounds never cut it.
func ambience(sound: StringName, volume_db: float) -> AudioStreamPlayer:
	var bed: AudioStreamPlayer = AudioStreamPlayer.new()
	bed.stream = _pick(sound)
	bed.bus = &"SFX"
	bed.volume_db = volume_db
	add_child(bed)
	if bed.stream == null:
		push_error("Missing ambience %s" % sound)
		return bed
	bed.play()
	return bed


func has_sound(sound: StringName) -> bool:
	return _pick(sound) != null


## Direction word of a point as heard by the listener: ahead, behind, left or right.
static func direction_of(listener_transform: Transform3D, where: Vector3) -> String:
	var local: Vector3 = listener_transform.affine_inverse() * where
	if absf(local.x) > absf(local.z):
		return "CAPTION_RIGHT" if local.x > 0.0 else "CAPTION_LEFT"
	return "CAPTION_AHEAD" if local.z < 0.0 else "CAPTION_BEHIND"


func _caption(sound: StringName, where: Vector3) -> void:
	if not CAPTIONS.has(sound) or listener == null:
		return
	caption.emit(CAPTIONS[sound], direction_of(listener.global_transform, where))


func _pick(sound: StringName) -> AudioStream:
	if not _streams.has(sound):
		_streams[sound] = _load_variants(sound)
	var variants: Array = _streams[sound]
	if variants.is_empty():
		return null
	return variants[randi() % variants.size()]


static func _load_variants(sound: StringName) -> Array:
	var found: Array = []
	var single: String = SFX % sound
	if ResourceLoader.exists(single):
		found.append(load(single))
		return found
	for index: int in range(1, 9):
		var numbered: String = SFX % ("%s_%d" % [sound, index])
		if not ResourceLoader.exists(numbered):
			break
		found.append(load(numbered))
	if found.is_empty():
		push_error("Missing sound %s" % sound)
	return found
