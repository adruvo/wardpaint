extends GdUnitTestSuite
## Level layout files: reading, typed helpers, and a check of the references of level 1
## and the proving yard (every pickup, creature, marker, prompt action and text key they
## name exists).

const LEVEL: String = "res://content/levels/last_lantern.json"
const ARENA: String = "res://content/levels/arena.json"

var _data: LevelData


func before() -> void:
	_data = LevelData.load_file(LEVEL)
	TranslationServer.set_locale("en")


func test_level_one_loads_with_its_sections() -> void:
	assert_object(_data).is_not_null()
	assert_str(String(_data.id)).is_equal("last_lantern")
	assert_int(_data.items("houses").size()).is_greater(20)
	assert_int(_data.items("pickups").size()).is_greater(10)
	assert_int(_data.encounters().size()).is_equal(12)
	assert_bool(_data.items("bot_route").is_empty()).is_false()


func test_markers_are_points_on_the_ground_plane() -> void:
	var markers: Dictionary[StringName, Vector3] = _data.markers()
	assert_int(markers.size()).is_greater(5)
	assert_vector(markers[&"threshold_1"]).is_equal(Vector3(0, 0, 30))


func test_helpers_read_typed_values_and_fall_back() -> void:
	var entry: Dictionary = {"n": 2, "f": 1.5, "t": "x", "b": true, "p": [1, 2, 3], "q": [4, 5]}
	assert_float(LevelData.num(entry, "n", 0.0)).is_equal(2.0)
	assert_float(LevelData.num(entry, "missing", 7.0)).is_equal(7.0)
	assert_str(LevelData.text(entry, "t")).is_equal("x")
	assert_bool(LevelData.flag(entry, "b", false)).is_true()
	assert_bool(LevelData.flag(entry, "t", false)).is_false()
	assert_vector(LevelData.vec3(entry, "p")).is_equal(Vector3(1, 2, 3))
	assert_vector(LevelData.vec3(entry, "q")).is_equal(Vector3(4, 0, 5))
	assert_int(LevelData.points({"l": [[1, 2], [3, 4]]}, "l").size()).is_equal(2)


func _levels() -> Array[LevelData]:
	return [_data, LevelData.load_file(ARENA)]


func test_the_proving_yard_has_every_weapon_and_ward_and_a_translated_name() -> void:
	var arena: LevelData = LevelData.load_file(ARENA)
	var grants: Array[StringName] = []
	var pickups: Dictionary[StringName, PickupDef] = ContentLibrary.pickups()
	for entry: Dictionary in arena.items("pickups"):
		grants.append(pickups[StringName(LevelData.text(entry, "pickup"))].grants)
	for def: WeaponDef in ContentLibrary.weapons():
		if def.id != &"axe":
			assert_bool(grants.has(def.id)).override_failure_message(String(def.id)).is_true()
	for ward: StringName in [&"knot", &"star"]:
		assert_bool(grants.has(ward)).override_failure_message(String(ward)).is_true()
	assert_str(tr(arena.name_key)).is_not_equal(arena.name_key)


func test_every_pickup_and_creature_the_level_names_exists() -> void:
	for level: LevelData in _levels():
		_check_pickups_and_creatures(level)


func _check_pickups_and_creatures(level: LevelData) -> void:
	var pickups: Dictionary[StringName, PickupDef] = ContentLibrary.pickups()
	for entry: Dictionary in level.items("pickups"):
		var pickup: StringName = StringName(LevelData.text(entry, "pickup"))
		assert_bool(pickups.has(pickup)).override_failure_message(String(pickup)).is_true()
	var creatures: Array[StringName] = []
	for def: CreatureDef in ContentLibrary.creatures():
		creatures.append(def.id)
	var markers: Dictionary[StringName, Vector3] = level.markers()
	for encounter: EncounterDef in level.encounters().values():
		for wave: WaveDef in encounter.waves:
			for spawn: SpawnDef in wave.spawns:
				assert_bool(creatures.has(spawn.creature)).is_true()
				(
					assert_bool(markers.has(spawn.marker))
					. override_failure_message(String(spawn.marker))
					. is_true()
				)


func test_every_prompt_names_a_real_action_and_a_translated_text() -> void:
	var entries: Array[Dictionary] = []
	entries.append_array(_data.items("pickups"))
	entries.append_array(_data.items("zones"))
	var prompts: int = 0
	for entry: Dictionary in entries:
		if not entry.has("prompt"):
			continue
		prompts += 1
		var action: StringName = StringName(LevelData.text(entry, "action"))
		assert_bool(InputMap.has_action(action)).override_failure_message(String(action)).is_true()
		var key: String = LevelData.text(entry, "prompt")
		assert_str(tr(key)).override_failure_message(key).is_not_equal(key)
	assert_int(prompts).is_greater(4)
	assert_str(tr(_data.name_key)).is_not_equal(_data.name_key)


func test_every_encounter_a_zone_or_pickup_starts_is_defined() -> void:
	for level: LevelData in _levels():
		var encounters: Dictionary[StringName, EncounterDef] = level.encounters()
		var entries: Array[Dictionary] = []
		entries.append_array(level.items("pickups"))
		entries.append_array(level.items("zones"))
		for entry: Dictionary in entries:
			for key: String in ["start", "requires_encounter"]:
				if entry.has(key):
					var id: StringName = StringName(LevelData.text(entry, key))
					assert_bool(encounters.has(id)).override_failure_message(String(id)).is_true()


func test_the_bot_route_uses_only_known_step_fields() -> void:
	var known: Array[String] = [
		"to",
		"straight",
		"jump_at",
		"look",
		"use",
		"ward_at",
		"ward_slot",
		"weapon",
		"wait",
		"resume"
	]
	for level: LevelData in _levels():
		for step: Dictionary in level.items("bot_route"):
			for key: Variant in step.keys():
				assert_bool(known.has(str(key))).override_failure_message(str(key)).is_true()


func test_the_level_has_its_secrets_and_a_spawn_for_every_checkpoint() -> void:
	var secrets: int = 0
	var spawns: Array[String] = []
	for entry: Dictionary in _data.items("spawns"):
		spawns.append(LevelData.text(entry, "id"))
	for zone: Dictionary in _data.items("zones"):
		if zone.has("secret"):
			secrets += 1
		if zone.has("checkpoint"):
			var checkpoint: String = LevelData.text(zone, "checkpoint")
			assert_bool(spawns.has(checkpoint)).override_failure_message(checkpoint).is_true()
	assert_int(secrets).is_equal(LevelRunner.SECRET_TOTAL)


func test_every_locked_door_and_gate_has_its_key_in_the_level() -> void:
	var keys: Array[String] = []
	var pickups: Dictionary[StringName, PickupDef] = ContentLibrary.pickups()
	for entry: Dictionary in _data.items("pickups"):
		var def: PickupDef = pickups[StringName(LevelData.text(entry, "pickup"))]
		if def.kind == PickupDef.Kind.KEY:
			keys.append(String(def.grants))
	var locks: Array[String] = []
	for gate: Dictionary in _data.items("gates"):
		locks.append(LevelData.text(gate, "key"))
	for house: Dictionary in _data.items("houses"):
		var door: Dictionary = LevelData.dict(house, "door")
		if door.has("key"):
			locks.append(LevelData.text(door, "key"))
	assert_int(locks.size()).is_greater(1)
	for lock: String in locks:
		assert_bool(keys.has(lock)).override_failure_message(lock).is_true()


## Every layout's "loadout" names weapons, wards and ammunition that exist; level 1 has none
## (the painter arrives with nothing).
func test_every_loadout_names_content_that_exists_and_level_one_has_none() -> void:
	assert_bool(_data.root.has("loadout")).is_false()
	assert_bool(_data.loadout().is_empty()).is_true()
	var weapons: Array[StringName] = []
	for def: WeaponDef in ContentLibrary.weapons():
		weapons.append(def.id)
	var wards: Array[StringName] = []
	for def: WardDef in ContentLibrary.wards():
		wards.append(def.id)
	var ammo: Dictionary[StringName, AmmoDef] = ContentLibrary.ammo()
	for file: String in DirAccess.get_files_at("res://content/levels"):
		if not file.ends_with(".json"):
			continue
		var loadout: Loadout = LevelData.load_file("res://content/levels".path_join(file)).loadout()
		for weapon: StringName in loadout.weapons:
			assert_bool(weapons.has(weapon)).override_failure_message(file + " " + weapon).is_true()
		for ward: StringName in loadout.wards:
			assert_bool(wards.has(ward)).override_failure_message(file + " " + ward).is_true()
		for ammo_type: StringName in loadout.ammo:
			(
				assert_bool(ammo.has(ammo_type))
				. override_failure_message(file + " " + ammo_type)
				. is_true()
			)
		assert_float(loadout.limewash).is_less_equal(PlayerState.MAX_LIMEWASH)
		assert_float(loadout.armour).is_less_equal(PlayerState.MAX_ARMOUR)
		assert_float(loadout.health).is_less_equal(PlayerState.MAX_HEALTH)
