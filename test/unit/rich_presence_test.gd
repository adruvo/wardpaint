extends GdUnitTestSuite
## Rich presence lines on the offline backend and on Steam (FakeSteam), and the committed
## Steamworks token files (docs/release.md "Rich presence").


func before_test() -> void:
	TranslationServer.set_locale("en")


func after() -> void:
	TranslationServer.set_locale("en")


func _null() -> NullBackend:
	var backend: NullBackend = NullBackend.new()
	backend.initialize()
	return backend


func test_menu() -> void:
	var backend: NullBackend = _null()
	backend.set_rich_presence("level", "old")
	RichPresence.menu(backend)
	assert_dict(backend.rich_presence()).is_equal(
		{"status": "In the menu", RichPresence.DISPLAY: RichPresence.MENU}
	)


func test_campaign_level_names_chapter_and_level() -> void:
	var backend: NullBackend = _null()
	RichPresence.level(backend, &"last_lantern", "LEVEL_LAST_LANTERN", false)
	var shown: Dictionary[String, String] = backend.rich_presence()
	assert_str(shown["status"]).is_equal("Chapter 1 - The Last Lantern")
	assert_str(shown[RichPresence.DISPLAY]).is_equal(RichPresence.CAMPAIGN)
	assert_str(shown["chapter"]).is_equal("1")
	assert_str(shown["level"]).is_equal("last_lantern")


func test_time_trial_and_level_outside_the_campaign() -> void:
	var backend: NullBackend = _null()
	RichPresence.level(backend, &"last_lantern", "LEVEL_LAST_LANTERN", true)
	assert_str(backend.rich_presence()["status"]).is_equal("Time trial - The Last Lantern")
	assert_bool(backend.rich_presence().has("chapter")).is_false()
	RichPresence.level(backend, &"arena", "LEVEL_ARENA", false)
	assert_str(backend.rich_presence()[RichPresence.DISPLAY]).is_equal(RichPresence.LEVEL)
	assert_str(backend.rich_presence()["status"]).is_equal(tr("LEVEL_ARENA"))


func test_status_follows_the_language() -> void:
	TranslationServer.set_locale("sk")
	var backend: NullBackend = _null()
	RichPresence.level(backend, &"last_lantern", "LEVEL_LAST_LANTERN", false)
	assert_str(backend.rich_presence()["status"]).starts_with("1. kapitola - ")


func test_steam_gets_the_token_and_params() -> void:
	var steam: FakeSteam = FakeSteam.new()
	var backend: SteamBackend = SteamBackend.new(steam, 480)
	backend.initialize()
	RichPresence.level(backend, &"last_lantern", "LEVEL_LAST_LANTERN", true)
	assert_str(steam.rich_presence[RichPresence.DISPLAY]).is_equal(RichPresence.TIME_TRIAL)
	assert_str(steam.rich_presence["level"]).is_equal("last_lantern")
	RichPresence.menu(backend)
	assert_dict(steam.rich_presence).is_equal(
		{"status": "In the menu", RichPresence.DISPLAY: RichPresence.MENU}
	)


func test_every_campaign_level_has_a_name_in_both_languages() -> void:
	var names: Dictionary[String, String] = RichPresence.level_names()
	assert_bool(names.has("last_lantern")).is_true()
	assert_bool(names.has("arena")).is_true()
	assert_bool(names.has("morena")).is_true()
	for locale: String in PresenceTokens.STEAM_LANGUAGES:
		var texts: Dictionary = PresenceTokens.texts_of(locale)
		for id: String in names:
			assert_str(str(texts.get(names[id], ""))).override_failure_message(id).is_not_empty()


func test_vdf_tokens_use_steam_substitutions() -> void:
	var texts: Dictionary = {
		"PRESENCE_MENU": "Menu",
		"PRESENCE_CAMPAIGN": "Chapter {chapter} - {level}",
		"PRESENCE_TIME_TRIAL": "Trial - {level}",
		"PRESENCE_LEVEL": "{level}",
		"LEVEL_X": "Ex",
	}
	var text: String = PresenceTokens.vdf("sk", texts, {"x": "LEVEL_X"})
	assert_str(text).contains('"Language"\t"slovak"')
	assert_str(text).contains('"#Campaign"\t"Chapter %chapter% - {#Level_%level%}"')
	assert_str(text).contains('"#Level_x"\t"Ex"')


func test_committed_token_files_match_the_texts() -> void:
	var levels: Dictionary[String, String] = RichPresence.level_names()
	for locale: String in PresenceTokens.STEAM_LANGUAGES:
		var path: String = (
			"res://ci/steam/rich_presence_%s.vdf" % PresenceTokens.STEAM_LANGUAGES[locale]
		)
		var expected: String = PresenceTokens.vdf(locale, PresenceTokens.texts_of(locale), levels)
		(
			assert_str(FileAccess.get_file_as_string(path))
			. override_failure_message(path + " is stale: run tools\\rich_presence_tokens.cmd")
			. is_equal(expected)
		)
