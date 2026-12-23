extends GdUnitTestSuite
## Walks the real main menu scene with simulated keyboard and gamepad input.

const MENU: String = "res://src/ui/main_menu/main_menu.tscn"

var _dir: String


func before() -> void:
	_dir = create_temp_dir("menu_navigation")


func before_test() -> void:
	var settings_path: String = _dir.path_join("settings.cfg")
	if FileAccess.file_exists(settings_path):
		DirAccess.remove_absolute(settings_path)
	Settings.use_path(settings_path)
	Settings.set_language("en")
	Settings.set_reduced_motion(true)
	Save.use_path(_dir.path_join("save.json"))
	InputHints.set_device(InputGlyphs.Device.KEYBOARD)


func after() -> void:
	Settings.set_reduced_motion(false)
	InputHints.set_device(InputGlyphs.Device.KEYBOARD)


func _focused() -> String:
	var owner_control: Control = get_viewport().gui_get_focus_owner()
	return String(owner_control.name) if owner_control != null else ""


func _key(runner: GdUnitSceneRunner, key: Key) -> void:
	runner.simulate_key_pressed(key)
	await runner.await_input_processed()
	await runner.simulate_frames(2)


func _pad(runner: GdUnitSceneRunner, button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await runner.await_input_processed()
	await runner.simulate_frames(2)


## Opens the menu and moves focus to the Settings button.
func _menu_on_settings() -> GdUnitSceneRunner:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	return runner


## Moves focus down in the settings screen until check(focused) holds; false if never.
func _down_until(runner: GdUnitSceneRunner, check: Callable) -> bool:
	for step: int in 80:
		if check.call(get_viewport().gui_get_focus_owner()):
			return true
		await _key(runner, KEY_DOWN)
	return false


func test_new_game_is_focused_first_without_a_saved_run() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	assert_str(_focused()).is_equal("Play")
	var continue_button: Button = runner.find_child("Continue")
	var chapters: Button = runner.find_child("Chapters")
	assert_bool(continue_button.visible).is_false()
	assert_bool(chapters.visible).is_false()


func test_continue_and_chapters_show_when_the_save_has_them() -> void:
	Save.data["run"] = {"level": "last_lantern", "checkpoint": "lodge"}
	Save.data["levels"] = {"last_lantern": {"finished": true}}
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	assert_str(_focused()).is_equal("Continue")
	var chapters: Button = runner.find_child("Chapters")
	assert_bool(chapters.visible).is_true()
	Save.data["run"] = {}
	Save.data["levels"] = {}


func test_a_run_this_build_cannot_play_is_not_offered_to_continue() -> void:
	Save.data["run"] = {"level": "no_such_level", "checkpoint": "start"}
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	var continue_button: Button = runner.find_child("Continue")
	assert_bool(continue_button.visible).is_false()
	assert_str(_focused()).is_equal("Play")
	Save.data["run"] = {}


func test_the_chapter_screen_opens_with_keys_and_closes_back_to_its_button() -> void:
	Save.data["levels"] = {"last_lantern": {"finished": true, "best_time_ms": 401200}}
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	assert_str(_focused()).is_equal("Play")
	await _key(runner, KEY_DOWN)
	assert_str(_focused()).is_equal("Chapters")
	await _key(runner, KEY_ENTER)
	var screen: ChapterScreen = runner.find_child("ChapterScreen")
	assert_object(screen).is_not_null()
	assert_str(_focused()).is_equal("LastLantern")
	await _key(runner, KEY_RIGHT)
	assert_str(_focused()).is_equal("LastLanternTrial")
	await _key(runner, KEY_LEFT)
	assert_str(_focused()).is_equal("LastLantern")
	await _pad(runner, JOY_BUTTON_B)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("ChapterScreen", true, false)).is_null()
	assert_str(_focused()).is_equal("Chapters")
	Save.data["levels"] = {}


## Levels of chapter 1 whose layout is not in the repository yet are simply not listed.
func test_the_chapter_screen_lists_only_levels_whose_layout_exists() -> void:
	var records: Dictionary = {}
	for level_id: StringName in ContentLibrary.chapters()[0].levels:
		records[String(level_id)] = {"finished": true}
	Save.data["levels"] = records
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	await _key(runner, KEY_ENTER)
	var screen: ChapterScreen = runner.find_child("ChapterScreen")
	for level_id: StringName in ContentLibrary.chapters()[0].levels:
		var exists: bool = FileAccess.file_exists(CampaignFlow.path_of(level_id))
		var button: Button = screen.level_button(level_id)
		assert_bool(button != null).override_failure_message(String(level_id)).is_equal(exists)
	Save.data["levels"] = {}


func test_a_level_from_the_chapter_screen_asks_before_replacing_the_run() -> void:
	Save.data["run"] = {"level": "last_lantern", "checkpoint": "lodge"}
	Save.data["levels"] = {"last_lantern": {"finished": true}}
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	await _key(runner, KEY_DOWN)
	assert_str(_focused()).is_equal("Chapters")
	await _key(runner, KEY_ENTER)
	await _key(runner, KEY_ENTER)
	var dialog: ConfirmDialog = runner.find_child("ConfirmDialog")
	assert_object(dialog).is_not_null()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(dialog.cancel_button())
	await _key(runner, KEY_ENTER)
	await runner.simulate_frames(3)
	assert_str(_focused()).is_equal("LastLantern")
	await _key(runner, KEY_ENTER)
	await _key(runner, KEY_RIGHT)
	await _key(runner, KEY_ENTER)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("DifficultyDialog")).is_not_null()
	assert_str(_focused()).is_equal("Shepherd")
	await _key(runner, KEY_ESCAPE)
	await runner.simulate_frames(3)
	assert_str(_focused()).is_equal("LastLantern")
	assert_str(str(LevelLaunch.saved_run().get("checkpoint"))).is_equal("lodge")
	Save.data["run"] = {}
	Save.data["levels"] = {}


func test_keyboard_moves_focus_down_and_up() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	assert_str(_focused()).is_equal("Settings")
	await _key(runner, KEY_DOWN)
	assert_str(_focused()).is_equal("Quit")
	await _key(runner, KEY_UP)
	assert_str(_focused()).is_equal("Settings")


func test_gamepad_moves_focus_and_switches_hints() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	var hints: HintBar = runner.find_child("Hints")
	assert_array(Array(hints.shown_glyphs())).is_equal(["Enter", "Escape"])
	await _pad(runner, JOY_BUTTON_DPAD_DOWN)
	assert_str(_focused()).is_equal("Settings")
	assert_array(Array(hints.shown_glyphs())).is_equal(["A", "B"])
	await _key(runner, KEY_UP)
	assert_array(Array(hints.shown_glyphs())).is_equal(["Enter", "Escape"])


func test_enter_opens_settings_and_escape_returns_focus() -> void:
	var runner: GdUnitSceneRunner = await _menu_on_settings()
	await _key(runner, KEY_ENTER)
	var screen: SettingsScreen = runner.find_child("SettingsScreen")
	assert_object(screen).is_not_null()
	assert_object(get_viewport().gui_get_focus_owner()).is_instanceof(HSlider)
	await _key(runner, KEY_ESCAPE)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("SettingsScreen", true, false)).is_null()
	assert_str(_focused()).is_equal("Settings")


func test_gamepad_a_opens_settings_and_b_closes_it() -> void:
	var runner: GdUnitSceneRunner = await _menu_on_settings()
	await _pad(runner, JOY_BUTTON_A)
	assert_object(runner.find_child("SettingsScreen")).is_not_null()
	await _pad(runner, JOY_BUTTON_B)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("SettingsScreen", true, false)).is_null()


func test_settings_slider_changes_volume_with_keyboard() -> void:
	var runner: GdUnitSceneRunner = await _menu_on_settings()
	await _key(runner, KEY_ENTER)
	await _key(runner, KEY_LEFT)
	await _key(runner, KEY_LEFT)
	assert_float(Settings.data.master_volume).is_equal_approx(0.9, 0.001)
	await _key(runner, KEY_ESCAPE)
	var saved: SettingsData = SettingsData.new()
	saved.load_from(_dir.path_join("settings.cfg"))
	assert_float(saved.master_volume).is_equal_approx(0.9, 0.001)


func test_settings_focus_cannot_escape_to_the_menu_below() -> void:
	var runner: GdUnitSceneRunner = await _menu_on_settings()
	await _key(runner, KEY_ENTER)
	var screen: SettingsScreen = runner.find_child("SettingsScreen")
	for step: int in 30:
		await _key(runner, KEY_DOWN)
		var focused: Control = get_viewport().gui_get_focus_owner()
		assert_bool(focused != null and screen.is_ancestor_of(focused)).is_true()


func test_language_cycle_switches_texts_live() -> void:
	var runner: GdUnitSceneRunner = await _menu_on_settings()
	await _key(runner, KEY_ENTER)
	var is_language: Callable = func(focused: Control) -> bool:
		return focused is OptionCycle and (focused as OptionCycle).current_text() == "English"
	assert_bool(await _down_until(runner, is_language)).is_true()
	var cycle: OptionCycle = get_viewport().gui_get_focus_owner()
	await _key(runner, KEY_RIGHT)
	assert_str(cycle.current_text()).is_equal("Slovenčina")
	assert_str(TranslationServer.get_locale()).is_equal("sk")
	assert_str(tr("MENU_SETTINGS")).is_equal("Nastavenia")
	await _key(runner, KEY_LEFT)
	assert_str(TranslationServer.get_locale()).is_equal("en")


func test_rebinding_a_key_from_the_settings_screen() -> void:
	var runner: GdUnitSceneRunner = await _menu_on_settings()
	await _key(runner, KEY_ENTER)
	var screen: SettingsScreen = runner.find_child("SettingsScreen")
	await _key(runner, KEY_Q)
	assert_int(screen.page).is_equal(SettingsPages.Page.BINDINGS)
	var is_move_up: Callable = func(focused: Control) -> bool:
		return focused is Button and (focused as Button).text == "W"
	assert_bool(await _down_until(runner, is_move_up)).is_true()
	var button: Button = get_viewport().gui_get_focus_owner()
	await _key(runner, KEY_ENTER)
	assert_bool(screen.is_listening()).is_true()
	await _key(runner, KEY_I)
	assert_bool(screen.is_listening()).is_false()
	assert_str(button.text).is_equal("I")
	assert_str(InputGlyphs.action_text(&"move_up", InputGlyphs.Device.KEYBOARD)).is_equal("I")
	await _key(runner, KEY_ENTER)
	await _key(runner, KEY_ESCAPE)
	assert_bool(screen.is_listening()).is_false()
	assert_str(button.text).is_equal("I")
	Settings.reset_bindings()


func test_tabs_switch_with_keys_and_shoulder_buttons() -> void:
	var runner: GdUnitSceneRunner = await _menu_on_settings()
	await _key(runner, KEY_ENTER)
	var screen: SettingsScreen = runner.find_child("SettingsScreen")
	assert_int(screen.page).is_equal(SettingsPages.Page.DISPLAY)
	await _key(runner, KEY_E)
	assert_int(screen.page).is_equal(SettingsPages.Page.ACCESSIBILITY)
	var focused: Control = get_viewport().gui_get_focus_owner()
	assert_bool(focused is CheckButton and screen.is_ancestor_of(focused)).is_true()
	await _pad(runner, JOY_BUTTON_RIGHT_SHOULDER)
	assert_int(screen.page).is_equal(SettingsPages.Page.HUD)
	await _pad(runner, JOY_BUTTON_LEFT_SHOULDER)
	await _pad(runner, JOY_BUTTON_LEFT_SHOULDER)
	assert_int(screen.page).is_equal(SettingsPages.Page.DISPLAY)
	var tabs: Node = screen.find_child("Tabs", true, false)
	var hud_tab: Button = tabs.get_child(SettingsPages.Page.HUD)
	hud_tab.pressed.emit()
	await runner.simulate_frames(2)
	assert_int(screen.page).is_equal(SettingsPages.Page.HUD)
	assert_bool(hud_tab.button_pressed).is_true()


func test_hud_tab_changes_apply_at_once() -> void:
	var runner: GdUnitSceneRunner = await _menu_on_settings()
	await _key(runner, KEY_ENTER)
	var screen: SettingsScreen = runner.find_child("SettingsScreen")
	screen.show_page(SettingsPages.Page.HUD)
	await runner.simulate_frames(2)
	var slider: HSlider = screen.find_children("*", "HSlider", true, false)[0]
	slider.grab_focus()
	await _key(runner, KEY_LEFT)
	assert_float(Settings.data.hud_scale).is_equal_approx(0.95, 0.001)
	await _key(runner, KEY_ESCAPE)
	var saved: SettingsData = SettingsData.new()
	saved.load_from(_dir.path_join("settings.cfg"))
	assert_float(saved.hud_scale).is_equal_approx(0.95, 0.001)


func test_escape_asks_before_quitting_and_cancel_is_default() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_ESCAPE)
	var dialog: ConfirmDialog = runner.find_child("ConfirmDialog")
	assert_object(dialog).is_not_null()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(dialog.cancel_button())
	await _key(runner, KEY_RIGHT)
	assert_object(get_viewport().gui_get_focus_owner()).is_same(dialog.confirm_button())
	await _key(runner, KEY_LEFT)
	await _key(runner, KEY_ENTER)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("ConfirmDialog", true, false)).is_null()
	assert_str(_focused()).is_equal("Play")
