extends GdUnitTestSuite
## The milestone 1 options (plan.md): FOV, head bob, sway, landing dip, recoil kick, hit
## pause, mouse sensitivity with cm per turn, DPI, invert, pad sensitivity and curve, aim
## assist, crosshair, subtitles, captions, prompts, crouch toggle, quality. Each one is set
## through Settings, survives a save and load, and is clamped when the file is bad.

var _dir: String


func before() -> void:
	_dir = create_temp_dir("settings_options")


func before_test() -> void:
	Settings.use_path(_dir.path_join("settings.cfg"))
	Settings.reset_to_defaults()


func after() -> void:
	Settings.reset_to_defaults()


func test_every_option_is_set_saved_and_loaded_back() -> void:
	var values: Dictionary[StringName, Variant] = {
		&"fov": 110.0,
		&"head_bob": 0.0,
		&"weapon_sway": 0.4,
		&"landing_dip": false,
		&"recoil_kick": false,
		&"hit_pause": false,
		&"mouse_sensitivity": 1.7,
		&"mouse_dpi": 1600,
		&"invert_y": true,
		&"pad_sensitivity": 1.6,
		&"pad_curve": SettingsData.PadCurve.PRECISE,
		&"aim_assist": 0,
		&"crosshair_shape": 5,
		&"crosshair_color": 3,
		&"crosshair_size": 1.4,
		&"subtitles": false,
		&"captions": false,
		&"prompts": false,
		&"crouch_toggle": true,
		&"quality": SettingsData.Quality.ULTRA,
	}
	for key: StringName in Settings.PLAIN_OPTIONS:
		(
			assert_bool(values.has(key))
			. override_failure_message("no test value for %s" % key)
			. is_true()
		)
	for key: StringName in values:
		Settings.set_option(key, values[key])
	Settings.save()
	var loaded: SettingsData = SettingsData.new()
	assert_int(loaded.load_from(_dir.path_join("settings.cfg"))).is_equal(OK)
	for key: StringName in values:
		assert_str(str(loaded.get(key))).override_failure_message(String(key)).is_equal(
			str(values[key])
		)


func test_options_are_clamped_like_a_bad_file() -> void:
	Settings.set_option(&"fov", 300.0)
	assert_float(Settings.data.fov).is_equal(SettingsData.FOV_MAX)
	Settings.set_option(&"crosshair_shape", 99)
	assert_int(Settings.data.crosshair_shape).is_equal(SettingsData.CROSSHAIR_SHAPES - 1)
	Settings.set_option(&"mouse_dpi", 777)
	assert_int(Settings.data.mouse_dpi).is_equal(800)
	Settings.set_option(&"aim_assist", -4)
	assert_int(Settings.data.aim_assist).is_equal(0)


func test_a_change_is_announced_on_the_event_bus() -> void:
	var changed: Array[StringName] = []
	var listen: Callable = func(key: StringName) -> void: changed.append(key)
	Events.setting_changed.connect(listen)
	Settings.set_option(&"quality", SettingsData.Quality.LOW)
	Events.setting_changed.disconnect(listen)
	assert_array(changed).contains([&"quality"])


func test_sensitivity_shows_as_centimetres_per_full_turn() -> void:
	Settings.set_option(&"mouse_sensitivity", 2.5)
	Settings.set_option(&"mouse_dpi", 800)
	assert_float(Settings.data.cm_per_turn()).is_equal_approx(20.78, 0.05)
	Settings.set_option(&"mouse_dpi", 1600)
	assert_float(Settings.data.cm_per_turn()).is_equal_approx(10.39, 0.05)
