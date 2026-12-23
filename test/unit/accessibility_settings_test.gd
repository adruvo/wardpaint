extends GdUnitTestSuite
## The milestone 2 options of SettingsSchema (docs/gdd.md "Accessibility and comfort"):
## each has a default, is set through Settings, survives a save and load, is clamped when
## the file is bad, goes back on reset and is applied at once.

var _dir: String


func before() -> void:
	_dir = create_temp_dir("accessibility_settings")


func before_test() -> void:
	Settings.use_path(_dir.path_join("settings.cfg"))
	Settings.reset_to_defaults()


func after() -> void:
	Settings.reset_to_defaults()


func _test_values() -> Dictionary[StringName, Variant]:
	return {
		&"crosshair_opacity": 0.6,
		&"crosshair_outline": false,
		&"centre_dot": true,
		&"hud_scale": 1.25,
		&"hud_opacity": 0.5,
		&"minimal_hud": true,
		&"hud_outline": true,
		&"text_size": 1.3,
		&"flash_reduction": true,
		&"auto_weapon_switch": false,
		&"caption_size": 2,
		&"caption_background": 2,
		&"caption_direction": false,
		&"pad_sensitivity_y": 0.7,
		&"pad_inner_deadzone": 0.2,
		&"pad_outer_deadzone": 0.8,
	}


func test_defaults() -> void:
	var data: SettingsData = SettingsData.new()
	assert_float(data.crosshair_opacity).is_equal(1.0)
	assert_bool(data.crosshair_outline).is_true()
	assert_bool(data.centre_dot).is_false()
	assert_float(data.hud_scale).is_equal(1.0)
	assert_float(data.hud_opacity).is_equal(1.0)
	assert_bool(data.minimal_hud or data.hud_outline or data.flash_reduction).is_false()
	assert_float(data.text_size).is_equal(1.0)
	assert_bool(data.auto_weapon_switch).is_true()
	assert_int(data.caption_size).is_equal(0)
	assert_int(data.caption_background).is_equal(1)
	assert_bool(data.caption_direction).is_true()
	assert_float(data.pad_sensitivity_y).is_equal(1.0)
	assert_float(data.pad_inner_deadzone).is_equal(0.12)
	assert_float(data.pad_outer_deadzone).is_equal(0.95)


func test_every_option_is_set_saved_loaded_and_reset() -> void:
	var values: Dictionary[StringName, Variant] = _test_values()
	for key: StringName in SettingsSchema.keys():
		assert_bool(values.has(key)).override_failure_message("no value for %s" % key).is_true()
		assert_bool(Settings.is_option(key)).is_true()
	for key: StringName in values:
		Settings.set_option(key, values[key])
	Settings.save()
	var loaded: SettingsData = SettingsData.new()
	assert_int(loaded.load_from(_dir.path_join("settings.cfg"))).is_equal(OK)
	for key: StringName in values:
		assert_str(str(loaded.get(key))).override_failure_message(String(key)).is_equal(
			str(values[key])
		)
	Settings.reset_to_defaults()
	var fresh: SettingsData = SettingsData.new()
	for key: StringName in values:
		assert_str(str(Settings.data.get(key))).is_equal(str(fresh.get(key)))


func test_bad_values_are_clamped_or_ignored() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("hud", "hud_scale", 9.0)
	config.set_value("hud", "hud_opacity", -1.0)
	config.set_value("hud", "centre_dot", "yes")
	config.set_value("captions", "caption_size", 7)
	config.set_value("pad", "pad_inner_deadzone", NAN)
	config.set_value("comfort", "text_size", "big")
	var data: SettingsData = SettingsData.new()
	data.read_config(config)
	assert_float(data.hud_scale).is_equal(1.5)
	assert_float(data.hud_opacity).is_equal(0.25)
	assert_bool(data.centre_dot).is_false()
	assert_int(data.caption_size).is_equal(SettingsSchema.CAPTION_SIZES - 1)
	assert_float(data.pad_inner_deadzone).is_equal(0.12)
	assert_float(data.text_size).is_equal(1.0)


func test_ui_scale_goes_down_to_three_quarters() -> void:
	Settings.set_ui_scale(0.5)
	assert_float(Settings.data.ui_scale).is_equal(0.75)
	Settings.set_ui_scale(1.0)


func test_flash_reduction_caps_lights_and_dims_sprites_at_once() -> void:
	assert_float(FlashLimit.light(7.0)).is_equal(7.0)
	Settings.set_option(&"flash_reduction", true)
	assert_bool(FlashLimit.on).is_true()
	assert_float(FlashLimit.light(7.0)).is_equal(FlashLimit.LIGHT_CAP)
	assert_float(FlashLimit.light(0.5)).is_equal(0.5)
	var dimmed: Color = FlashLimit.sprite(Color(2.0, 1.0, 0.5, 0.8))
	assert_float(dimmed.r).is_equal_approx(2.0 * FlashLimit.SPRITE_SHARE, 0.001)
	assert_float(dimmed.a).is_equal_approx(0.8, 0.001)
	Settings.reset_to_defaults()
	assert_bool(FlashLimit.on).is_false()


func test_text_size_scales_the_theme_from_its_own_sizes() -> void:
	var theme: Theme = Theme.new()
	theme.default_font_size = 20
	theme.set_font_size(&"font_size", &"Label", 30)
	TextScale.apply(theme, 1.5)
	assert_int(theme.default_font_size).is_equal(30)
	assert_int(theme.get_font_size(&"font_size", &"Label")).is_equal(45)
	TextScale.apply(theme, 1.0)
	assert_int(theme.get_font_size(&"font_size", &"Label")).is_equal(30)


func test_text_size_reaches_the_project_theme() -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	if theme == null:
		return
	var before_size: int = theme.default_font_size
	Settings.set_option(&"text_size", 1.5)
	assert_int(theme.default_font_size).is_greater(before_size)
	Settings.set_option(&"text_size", 1.0)
	assert_int(theme.default_font_size).is_equal(before_size)


func test_colour_safe_palette_is_one_lookup() -> void:
	Settings.set_color_safe_palette(false)
	assert_str(Palette.role(Palette.Role.DANGER).to_html(false)).is_equal("d9454d")
	assert_str(Palette.glow(Color("d9454d")).to_html(false)).is_equal("d9454d")
	Settings.set_color_safe_palette(true)
	assert_str(Palette.negative().to_html(false)).is_equal("e08a1e")
	assert_str(Palette.pickup().to_html(false)).is_equal("4cc9f0")
	assert_str(Palette.glow(Color("d9454d")).to_html(false)).is_equal("e08a1e")
	var wisp: Color = Color("7ff2d0") * 3.0
	var bright: Color = Palette.glow(wisp)
	var peak: float = maxf(wisp.r, maxf(wisp.g, wisp.b))
	assert_float(bright.b).is_equal_approx(Color("4cc9f0").b * peak, 0.01)
	var lantern: Color = Color("ffb35c")
	assert_str(Palette.glow(lantern).to_html()).is_equal(lantern.to_html())
	Settings.set_color_safe_palette(false)


func test_pad_dead_zones_and_split_sensitivity() -> void:
	var linear: SettingsData.PadCurve = SettingsData.PadCurve.LINEAR
	assert_vector(InputSampler.shape_stick(Vector2(0.15, 0), linear, 0.2, 0.9)).is_equal(
		Vector2.ZERO
	)
	var mid: Vector2 = InputSampler.shape_stick(Vector2(0.55, 0), linear, 0.2, 0.9)
	assert_float(mid.x).is_equal_approx(0.5, 0.001)
	assert_float(InputSampler.shape_stick(Vector2(0, 0.9), linear, 0.2, 0.9).y).is_equal_approx(
		1.0, 0.0001
	)
	var curved: Vector2 = InputSampler.shape_stick(
		Vector2(0.55, 0), SettingsData.PadCurve.EXPONENTIAL, 0.2, 0.9
	)
	assert_float(curved.x).is_equal_approx(0.25, 0.001)
	Settings.set_option(&"pad_sensitivity_y", 0.4)
	assert_float(Settings.data.pad_sensitivity_y).is_equal(0.4)
	assert_float(Settings.data.pad_sensitivity).is_equal(1.0)


func test_auto_weapon_switch_gates_the_pickup_switch() -> void:
	var session: Session = Session.new(&"arena", 7, {})
	session.auto_switch = false
	var held: StringName = session.weapons.current
	assert_bool(session.take_pickup(&"shotgun")).is_true()
	assert_array(session.player.weapons).contains([&"shotgun"])
	assert_str(String(session.weapons.current)).is_equal(String(held))
	session.auto_switch = true
	assert_bool(session.take_pickup(&"rifle")).is_true()
	assert_str(String(session.weapons.current)).is_equal("rifle")


func test_setting_pages_build_every_row_with_texts() -> void:
	for page: int in SettingsPages.TITLES.size():
		assert_str(tr(SettingsPages.TITLES[page])).is_not_equal(SettingsPages.TITLES[page])
		if page == SettingsPages.Page.BINDINGS:
			continue
		var column: VBoxContainer = auto_free(VBoxContainer.new())
		SettingsPages.build(page as SettingsPages.Page, SettingsRows.new(column))
		assert_int(column.get_child_count()).is_greater(2)
		for label: Label in column.find_children("*", "Label", true, false):
			var holder: Node = label.get_parent()
			var is_section: bool = holder is MarginContainer
			var is_title: bool = holder.get_parent() is PanelContainer and label.get_index() == 0
			if not (is_section or is_title) or label.text == "":
				continue
			assert_str(tr(label.text)).override_failure_message(label.text).is_not_equal(label.text)
