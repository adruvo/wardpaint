extends GdUnitTestSuite
## The chapter screen on its own, with a campaign made for the test: which levels it lists
## and how (open, locked, time trial or not), the records it shows, focus by keyboard and
## pad, and switching chapters.

const CHAPTER_ONE: Array[StringName] = [&"last_lantern", &"painted_houses", &"granary", &"belfry"]
const NAMES: Array[String] = [
	"LEVEL_LAST_LANTERN", "LEVEL_PAINTED_HOUSES", "LEVEL_GRANARY", "LEVEL_BELFRY"
]


func before() -> void:
	Settings.set_language("en")
	Settings.set_reduced_motion(true)
	InputHints.set_device(InputGlyphs.Device.KEYBOARD)


func after() -> void:
	Settings.set_reduced_motion(false)


func _campaign(built: Array[StringName], demo: DemoDef = null) -> Campaign:
	var one: ChapterDef = ChapterDef.new()
	one.number = 1
	one.levels = CHAPTER_ONE
	one.level_name_keys = NAMES
	var two: ChapterDef = ChapterDef.new()
	two.number = 2
	two.levels = [&"woodcutters_path"]
	two.level_name_keys = ["LEVEL_WOODCUTTERS_PATH"]
	return Campaign.new([one, two], built, demo)


func _records() -> Dictionary:
	return {
		"last_lantern":
		{"finished": true, "best_time_ms": 401200, "secrets": ["a", "b"], "par_beaten": true},
		"painted_houses": {"finished": true, "best_time_ms": 1000000, "secrets": []},
	}


func _open(campaign: Campaign, records: Dictionary) -> ChapterScreen:
	var blocked: Control = auto_free(Control.new())
	add_child(blocked)
	var screen: ChapterScreen = auto_free(ChapterScreen.create(campaign, records))
	UiOverlay.open(blocked, screen, self)
	await get_tree().process_frame
	await get_tree().process_frame
	return screen


func _key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame
	await get_tree().process_frame


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame
	await get_tree().process_frame


func _focused() -> Control:
	return get_viewport().gui_get_focus_owner()


func _texts(screen: ChapterScreen) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for label: Label in screen.find_children("*", "Label", true, false):
		result.append(label.text)
	return result


func test_open_levels_have_buttons_and_records_and_the_rest_is_locked() -> void:
	var screen: ChapterScreen = await _open(_campaign(CHAPTER_ONE), _records())
	assert_object(screen.level_button(&"last_lantern")).is_not_null()
	assert_object(screen.level_button(&"painted_houses")).is_not_null()
	(
		assert_object(screen.level_button(&"granary"))
		. override_failure_message("the level after a finished one is open")
		. is_not_null()
	)
	assert_object(screen.level_button(&"belfry")).is_null()
	assert_object(screen.trial_button(&"last_lantern")).is_not_null()
	assert_object(screen.trial_button(&"painted_houses")).is_not_null()
	assert_object(screen.trial_button(&"granary")).is_null()
	var texts: PackedStringArray = _texts(screen)
	assert_bool(texts.has("Chapter 1")).is_true()
	assert_bool(texts.has("6:41.20")).is_true()
	assert_bool(texts.has("2 / 3")).is_true()
	assert_bool(texts.has("LEVEL_BELFRY")).override_failure_message("locked name shown").is_true()
	assert_bool(texts.has("CHAPTER_LOCKED")).is_true()
	assert_bool(texts.has("CHAPTER_TRIAL_LOCKED")).is_true()


func test_a_level_missing_from_the_build_is_not_listed() -> void:
	var built: Array[StringName] = [&"last_lantern", &"granary"]
	var screen: ChapterScreen = await _open(_campaign(built), _records())
	assert_object(screen.level_button(&"painted_houses")).is_null()
	assert_bool(_texts(screen).has("LEVEL_PAINTED_HOUSES")).is_false()
	assert_bool(_texts(screen).has("LEVEL_BELFRY")).is_false()
	assert_object(screen.level_button(&"last_lantern")).is_not_null()


func test_focus_walks_levels_and_steps_over_to_the_time_trial() -> void:
	var screen: ChapterScreen = await _open(
		_campaign(CHAPTER_ONE), {"last_lantern": _records()["last_lantern"]}
	)
	assert_object(_focused()).is_same(screen.level_button(&"last_lantern"))
	await _key(KEY_DOWN)
	assert_object(_focused()).is_same(screen.level_button(&"painted_houses"))
	await _key(KEY_DOWN)
	assert_object(_focused()).override_failure_message("stays on the last open level").is_same(
		screen.level_button(&"painted_houses")
	)
	await _pad(JOY_BUTTON_DPAD_UP)
	await _key(KEY_RIGHT)
	assert_object(_focused()).is_same(screen.trial_button(&"last_lantern"))
	await _key(KEY_DOWN)
	assert_object(_focused()).is_same(screen.level_button(&"painted_houses"))


func test_buttons_and_back_emit_their_signals() -> void:
	var screen: ChapterScreen = await _open(_campaign(CHAPTER_ONE), _records())
	var chosen: Array[StringName] = []
	screen.level_chosen.connect(func(level_id: StringName) -> void: chosen.append(level_id))
	screen.trial_chosen.connect(func(level_id: StringName) -> void: chosen.append(&"trial"))
	var closed: Array[bool] = []
	screen.closed.connect(func() -> void: closed.append(true))
	await _key(KEY_ENTER)
	screen.trial_button(&"painted_houses").pressed.emit()
	assert_array(chosen).is_equal([&"last_lantern", &"trial"])
	await _pad(JOY_BUTTON_B)
	assert_array(closed).is_equal([true])


func test_the_demo_leaves_the_second_time_trial_to_the_full_game() -> void:
	var demo: DemoDef = DemoDef.new()
	demo.levels = [&"last_lantern", &"painted_houses"]
	demo.time_trials = [&"last_lantern"]
	var screen: ChapterScreen = await _open(_campaign(CHAPTER_ONE, demo), _records())
	assert_object(screen.trial_button(&"last_lantern")).is_not_null()
	assert_object(screen.trial_button(&"painted_houses")).is_null()
	assert_object(screen.level_button(&"granary")).is_null()
	assert_bool(_texts(screen).has("LEVEL_GRANARY")).is_false()
	assert_bool(_texts(screen).has("CHAPTER_TRIAL_FULL_GAME")).is_true()


func test_tabs_switch_between_chapters_with_levels() -> void:
	var built: Array[StringName] = [&"last_lantern", &"woodcutters_path"]
	var screen: ChapterScreen = await _open(_campaign(built), _records())
	assert_int(screen.page).is_equal(0)
	assert_bool(_texts(screen).has("1 / 2")).is_true()
	await _key(KEY_E)
	assert_int(screen.page).is_equal(1)
	assert_bool(_texts(screen).has("Chapter 2")).is_true()
	assert_object(screen.level_button(&"last_lantern")).is_null()
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	assert_int(screen.page).is_equal(0)
	assert_object(_focused()).is_same(screen.level_button(&"last_lantern"))
