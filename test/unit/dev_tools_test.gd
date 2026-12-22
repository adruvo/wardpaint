extends GdUnitTestSuite


func test_dev_tools_argument_parsing() -> void:
	var arguments: PackedStringArray = PackedStringArray(["--autoplay=smoke", "--bench", "x"])
	assert_str(DevTools.argument(arguments, "--autoplay")).is_equal("smoke")
	assert_str(DevTools.argument(arguments, "--bench")).is_equal("1")
	assert_str(DevTools.argument(arguments, "--missing")).is_equal("")
	assert_str(DevTools.argument(PackedStringArray(["--autoplayer=1"]), "--autoplay")).is_equal("")


func test_dev_tools_scripts_exist_and_tests_are_not_automated() -> void:
	for flag: String in DevTools.TOOLS:
		assert_bool(ResourceLoader.exists(DevTools.TOOLS[flag])).is_true()
	assert_bool(DevTools.is_automated()).is_false()
	DevTools.force_automated = true
	assert_bool(DevTools.is_automated()).is_true()
	DevTools.force_automated = false
