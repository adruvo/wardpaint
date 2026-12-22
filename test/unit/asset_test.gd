extends GdUnitTestSuite
## The asset test of plan.md: everything the code and content name exists, every file in
## assets/ is described where its origin is written down, fonts carry their licence, and no
## file is named like a stand-in.

const SOURCE_FOLDERS: Array[String] = ["res://src", "res://content"]
const SOUND_CALL: String = '\\.(?:at|own|ambience|play_ui)\\(&"([a-z0-9_]+)"'
const RES_PATH: String = '"(res://[A-Za-z0-9_/.\\-]+\\.[a-z0-9]+)"'
const CREATURE_SOUNDS: Array[String] = ["alert", "windup", "attack", "hit", "death"]
const STAND_IN_WORDS: Array[String] = ["placeholder", "dummy", "temp", "todo", "test"]


func test_every_path_in_code_and_content_exists() -> void:
	var paths: Dictionary[String, String] = _matches(RES_PATH, ["gd", "json", "tres", "tscn"])
	assert_int(paths.size()).is_greater(20)
	for path: String in paths:
		if path.contains("%"):
			continue
		var exists: bool = ResourceLoader.exists(path) or FileAccess.file_exists(path)
		assert_bool(exists).override_failure_message("%s names %s" % [paths[path], path]).is_true()


func test_every_sound_the_code_plays_exists() -> void:
	var sounds: Dictionary[String, String] = _matches(SOUND_CALL, ["gd"])
	assert_int(sounds.size()).is_greater(15)
	for sound: String in sounds:
		_assert_sound(StringName(sound), sounds[sound])


func test_every_sound_of_weapons_and_creatures_exists() -> void:
	for path: String in _files("res://content/weapons", ["tres"]):
		var weapon: WeaponDef = load(path)
		for sound: StringName in [weapon.fire_sound, weapon.reload_sound]:
			if sound != &"":
				_assert_sound(sound, path)
		if weapon.tail_sound != &"":
			for room: String in ["house", "yard"]:
				_assert_sound(StringName("%s_%s" % [weapon.tail_sound, room]), path)
	for path: String in _files("res://content/creatures", ["tres"]):
		var creature: CreatureDef = load(path)
		for suffix: String in CREATURE_SOUNDS:
			_assert_sound(StringName("%s_%s" % [creature.sound_prefix, suffix]), path)


func test_every_sound_file_is_described_in_the_audio_readme() -> void:
	var readme: String = FileAccess.get_file_as_string("res://assets/audio/README.md")
	for path: String in _files("res://assets/audio", ["wav", "ogg"]):
		var name: String = path.get_file().get_basename()
		var described: bool = readme.contains("| %s |" % name)
		assert_bool(described).override_failure_message("%s not in README" % name).is_true()


func test_every_font_has_its_licence_next_to_it() -> void:
	var fonts: PackedStringArray = _files("res://assets/fonts", ["ttf", "otf"])
	assert_int(fonts.size()).is_greater(0)
	for path: String in fonts:
		var family: String = path.get_file().get_slice("-", 0)
		var own: String = path.get_base_dir().path_join("%s-OFL.txt" % family)
		var shared: String = path.get_base_dir().path_join("OFL.txt")
		var licence: String = own if FileAccess.file_exists(own) else shared
		var text: String = FileAccess.get_file_as_string(licence)
		assert_bool(text.contains("SIL OPEN FONT LICENSE")).override_failure_message(path).is_true()
		assert_bool(text.replace(" ", "").contains(family)).override_failure_message(path).is_true()


func test_no_asset_is_named_like_a_stand_in() -> void:
	for path: String in _files("res://assets", []):
		var name: String = path.get_file().to_lower()
		for word: String in STAND_IN_WORDS:
			assert_bool(name.contains(word)).override_failure_message(path).is_false()


func _assert_sound(sound: StringName, where: String) -> void:
	var single: bool = ResourceLoader.exists(AudioCues.SFX % sound)
	var variant: bool = ResourceLoader.exists(AudioCues.SFX % ("%s_1" % sound))
	var message: String = "%s plays %s, no file" % [where, sound]
	assert_bool(single or variant).override_failure_message(message).is_true()


## First capture group of pattern in every source file with one of the extensions, with
## the file that has it.
func _matches(pattern: String, extensions: Array[String]) -> Dictionary[String, String]:
	var regex: RegEx = RegEx.create_from_string(pattern)
	var found: Dictionary[String, String] = {}
	for folder: String in SOURCE_FOLDERS:
		for path: String in _files(folder, extensions):
			var text: String = FileAccess.get_file_as_string(path)
			for result: RegExMatch in regex.search_all(text):
				found[result.get_string(1)] = path
	return found


## Files under folder (recursive) with one of the extensions; all files when empty. Import
## and uid side files are left out.
static func _files(folder: String, extensions: Array[String]) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var directory: DirAccess = DirAccess.open(folder)
	if directory == null:
		push_error("Cannot open %s" % folder)
		return found
	for sub: String in directory.get_directories():
		found.append_array(_files(folder.path_join(sub), extensions))
	for file: String in directory.get_files():
		var extension: String = file.get_extension()
		if extension in ["import", "uid"]:
			continue
		if extensions.is_empty() or extension in extensions:
			found.append(folder.path_join(file))
	return found


func test_every_font_has_every_letter_of_the_texts() -> void:
	var text: String = FileAccess.get_file_as_string("res://locale/strings.csv")
	var letters: Dictionary[int, bool] = {}
	for index: int in text.length():
		var code: int = text.unicode_at(index)
		if code > 32 and code != 0x22 and code != 0x2C:
			letters[code] = true
	for path: String in _files("res://assets/fonts", ["ttf", "otf"]):
		var font: FontFile = load(path)
		for code: int in letters:
			var message: String = "%s has no %s" % [path, String.chr(code)]
			assert_bool(font.has_char(code)).override_failure_message(message).is_true()
