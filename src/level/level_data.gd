class_name LevelData
extends RefCounted
## Reads a level layout (content/levels/*.json) and gives typed access to its parts. A
## layout lists the terrain, houses, fences, props, lanterns, pickups, doors, triggers,
## spawn markers and encounters; builders turn them into nodes.

var id: StringName = &""
var name_key: String = ""
var root: Dictionary = {}


static func load_file(path: String) -> LevelData:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot open level %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Level %s is not a JSON object" % path)
		return null
	var data: LevelData = LevelData.new()
	data.root = parsed
	data.id = StringName(text(data.root, "id"))
	data.name_key = text(data.root, "name_key")
	return data


## Par of the time trial from the fastest run we made ourselves ("trial_fastest_seconds"),
## 0 when the level has no time trial (docs/gdd.md "Time trial").
func par_ms() -> int:
	return TimeTrialRules.par_ms(roundi(num(root, "trial_fastest_seconds", 0.0) * 1000.0))


## The least kit the level starts with ("loadout"); empty when the layout has none.
func loadout() -> Loadout:
	return Loadout.from_data(dict(root, "loadout"))


func section(key: String) -> Dictionary:
	return dict(root, key)


func items(key: String) -> Array[Dictionary]:
	return list(root, key)


## Spawn markers by name, from the "markers" object.
func markers() -> Dictionary[StringName, Vector3]:
	var result: Dictionary[StringName, Vector3] = {}
	var raw: Dictionary = dict(root, "markers")
	for key: Variant in raw.keys():
		result[StringName(str(key))] = vec3(raw, str(key))
	return result


## Encounters as rule data, from the "encounters" list.
func encounters() -> Dictionary[StringName, EncounterDef]:
	var result: Dictionary[StringName, EncounterDef] = {}
	for raw: Dictionary in items("encounters"):
		var encounter: EncounterDef = EncounterDef.new()
		encounter.id = StringName(text(raw, "id"))
		for raw_wave: Dictionary in list(raw, "waves"):
			var wave: WaveDef = WaveDef.new()
			wave.after_left = int(num(raw_wave, "after_left", 0.0))
			wave.delay = num(raw_wave, "delay", 0.0)
			for raw_spawn: Dictionary in list(raw_wave, "spawns"):
				var spawn: SpawnDef = SpawnDef.new()
				spawn.creature = StringName(text(raw_spawn, "creature"))
				spawn.marker = StringName(text(raw_spawn, "marker"))
				spawn.pack = StringName(text(raw_spawn, "pack"))
				spawn.delay = num(raw_spawn, "delay", 0.0)
				spawn.alerted = flag(raw_spawn, "alerted", true)
				spawn.from_level = _spawn_level(raw_spawn, encounter.id)
				wave.spawns.append(spawn)
			encounter.waves.append(wave)
		result[encounter.id] = encounter
	return result


## The easiest difficulty a spawn appears on, from its "from" name (all when missing).
static func _spawn_level(raw_spawn: Dictionary, encounter: StringName) -> int:
	var name: String = text(raw_spawn, "from")
	if name.is_empty():
		return DifficultyDef.Level.PILGRIM
	var level: int = Difficulty.level_of(name)
	if level < 0:
		push_error("Encounter %s: unknown difficulty %s" % [encounter, name])
		return DifficultyDef.Level.PILGRIM
	return level


static func dict(data: Dictionary, key: String) -> Dictionary:
	var value: Variant = data.get(key, {})
	if value is Dictionary:
		return value
	push_error("Level field %s is not an object" % key)
	return {}


static func list(data: Dictionary, key: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var value: Variant = data.get(key, [])
	if not value is Array:
		push_error("Level field %s is not a list" % key)
		return result
	var raw: Array = value
	for item: Variant in raw:
		if item is Dictionary:
			result.append(item)
		else:
			push_error("Level field %s holds a non-object" % key)
	return result


static func num(data: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = data.get(key, fallback)
	if value is float:
		var real: float = value
		return real
	if value is int:
		var whole: int = value
		return float(whole)
	push_error("Level field %s is not a number" % key)
	return fallback


static func text(data: Dictionary, key: String, fallback: String = "") -> String:
	var value: Variant = data.get(key, fallback)
	return str(value)


static func flag(data: Dictionary, key: String, fallback: bool) -> bool:
	var value: Variant = data.get(key, fallback)
	if value is bool:
		return value
	return fallback


static func vec3(data: Dictionary, key: String, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	var value: Variant = data.get(key, null)
	if value is Array:
		var raw: Array = value
		if raw.size() == 3:
			return Vector3(_f(raw[0]), _f(raw[1]), _f(raw[2]))
		if raw.size() == 2:
			return Vector3(_f(raw[0]), 0.0, _f(raw[1]))
	if value != null:
		push_error("Level field %s is not a point" % key)
	return fallback


## A list of points ([[x, z], ...] or [[x, y, z], ...]).
static func points(data: Dictionary, key: String) -> PackedVector3Array:
	var result: PackedVector3Array = PackedVector3Array()
	var value: Variant = data.get(key, [])
	if not value is Array:
		push_error("Level field %s is not a list of points" % key)
		return result
	var raw: Array = value
	for item: Variant in raw:
		result.append(vec3({"p": item}, "p"))
	return result


static func _f(value: Variant) -> float:
	if value is float:
		var real: float = value
		return real
	if value is int:
		var whole: int = value
		return float(whole)
	push_error("Level coordinate %s is not a number" % str(value))
	return 0.0
