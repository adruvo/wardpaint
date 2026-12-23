class_name ContentLibrary
extends RefCounted
## Loads the content resources under res://content by folder. Content is data; code reads
## it from here and never holds numbers a designer tunes.

const ROOT: String = "res://content"
const MOTOR: String = "res://content/player/motor.tres"


static func motor() -> MotorDef:
	var loaded: Resource = load(MOTOR)
	if loaded is MotorDef:
		var def: MotorDef = loaded
		return def
	push_error("Missing motor definition %s" % MOTOR)
	return MotorDef.new()


static func weapons() -> Array[WeaponDef]:
	var result: Array[WeaponDef] = []
	for item: Resource in _load_folder("weapons"):
		if item is WeaponDef:
			result.append(item)
	return result


static func creatures() -> Array[CreatureDef]:
	var result: Array[CreatureDef] = []
	for item: Resource in _load_folder("creatures"):
		if item is CreatureDef:
			result.append(item)
	return result


static func wards() -> Array[WardDef]:
	var result: Array[WardDef] = []
	for item: Resource in _load_folder("wards"):
		if item is WardDef:
			result.append(item)
	return result


static func ammo() -> Dictionary[StringName, AmmoDef]:
	var result: Dictionary[StringName, AmmoDef] = {}
	for item: Resource in _load_folder("ammo"):
		if item is AmmoDef:
			var def: AmmoDef = item
			result[def.id] = def
	return result


static func difficulties() -> Array[DifficultyDef]:
	var result: Array[DifficultyDef] = []
	for item: Resource in _load_folder("difficulty"):
		if item is DifficultyDef:
			result.append(item)
	result.sort_custom(func(a: DifficultyDef, b: DifficultyDef) -> bool: return a.level < b.level)
	return result


static func pickups() -> Dictionary[StringName, PickupDef]:
	var result: Dictionary[StringName, PickupDef] = {}
	for item: Resource in _load_folder("pickups"):
		if item is PickupDef:
			var def: PickupDef = item
			result[def.id] = def
	return result


## The chapters of the campaign in order.
static func chapters() -> Array[ChapterDef]:
	var result: Array[ChapterDef] = []
	for item: Resource in _load_folder("chapters"):
		if item is ChapterDef:
			result.append(item)
	result.sort_custom(func(a: ChapterDef, b: ChapterDef) -> bool: return a.number < b.number)
	return result


## The chapter a level belongs to, null for levels outside the campaign (the proving yard).
static func chapter_of(level_id: StringName) -> ChapterDef:
	for chapter: ChapterDef in chapters():
		if chapter.has_level(level_id):
			return chapter
	return null


static func achievements() -> Array[AchievementDef]:
	var result: Array[AchievementDef] = []
	for item: Resource in _load_folder("achievements"):
		if item is AchievementDef:
			result.append(item)
	return result


## Every resource file in content/<folder>, sorted by name so the order is stable.
static func _load_folder(folder: String) -> Array[Resource]:
	var result: Array[Resource] = []
	var path: String = ROOT.path_join(folder)
	var names: PackedStringArray = ResourceLoader.list_directory(path)
	names.sort()
	for file: String in names:
		if not file.ends_with(".tres"):
			continue
		var loaded: Resource = load(path.path_join(file))
		if loaded == null:
			push_error("Cannot load content %s" % path.path_join(file))
			continue
		result.append(loaded)
	return result
