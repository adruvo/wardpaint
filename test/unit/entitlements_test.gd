extends GdUnitTestSuite


func test_full_build_is_the_full_game() -> void:
	var rights: Entitlements = Entitlements.new(false)
	assert_bool(rights.is_full_game()).is_true()
	assert_bool(rights.is_demo()).is_false()


func test_demo_build_is_never_the_full_game() -> void:
	var rights: Entitlements = Entitlements.new(true)
	assert_bool(rights.is_full_game()).is_false()
	assert_bool(rights.is_demo()).is_true()


func test_test_runs_are_not_demo_builds() -> void:
	assert_bool(Entitlements.detect_demo()).is_false()
	assert_bool(Platform.entitlements.is_full_game()).is_true()


func test_game_config_ids_are_consistent() -> void:
	assert_str(GameConfig.GAME_ID).is_equal("wardpaint")
	assert_int(GameConfig.STEAM_APP_ID).is_greater(0)
	assert_array(Array(GameConfig.SUPPORTED_LOCALES)).contains(["en", "sk"])
