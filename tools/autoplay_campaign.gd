class_name AutoplayCampaign
extends RefCounted
## The campaign screens for the autoplay (--autoplay=campaign): the menu with a run and a
## finished level, the chapter screen as this build lists it, the same screen with all four
## levels of chapter 1 for a layout check (records seeded in memory, nothing launched), the
## demo's chapter screen and the demo end card. Real key and pad events move the focus.

var _host: Node


func show_all(host: Node) -> void:
	_host = host
	Save.data["levels"] = {
		"last_lantern":
		{
			"finished": true,
			"best_time_ms": 401_200,
			"secrets": ["pen", "hive"],
			"par_beaten": true,
		},
	}
	Save.data["run"] = {"level": "last_lantern", "checkpoint": "lodge"}
	SceneRouter.go_to_menu()
	await _host.get_tree().process_frame
	while SceneRouter.is_transitioning:
		await _host.get_tree().process_frame
	await _wait(1.0)
	await _call("shot", "menu_campaign")
	await _call("key", KEY_DOWN)
	await _call("key", KEY_DOWN)
	await _call("key", KEY_ENTER)
	await _wait(0.6)
	_expect(_screen() != null, "chapter screen open")
	await _call("key", KEY_RIGHT)
	await _call("shot", "chapters")
	await _call("pad", JOY_BUTTON_B)
	await _wait(0.4)
	_expect(_screen() == null, "chapter screen closed")
	await _layout(null, "chapters_layout")
	await _layout(CampaignFlow.demo_def(), "chapters_demo")
	await _demo_end()


## The chapter screen as it looks with every level of chapter 1 in the build.
func _layout(demo: DemoDef, label: String) -> void:
	var chapters: Array[ChapterDef] = ContentLibrary.chapters()
	var campaign: Campaign = Campaign.new(chapters, chapters[0].levels, demo)
	var saved: Dictionary = Save.data["levels"]
	var records: Dictionary = saved.duplicate(true)
	records["painted_houses"] = {
		"finished": true, "best_time_ms": 1_093_480, "secrets": ["a", "b", "c"]
	}
	var menu: Control = _host.get_tree().current_scene
	var content: Control = menu.find_child("Content", true, false)
	var screen: ChapterScreen = ChapterScreen.create(campaign, records)
	UiOverlay.open(content, screen, menu)
	await _wait(0.5)
	await _call("pad", JOY_BUTTON_DPAD_DOWN)
	await _call("shot", label)
	screen.close()
	await _wait(0.4)


func _demo_end() -> void:
	var card: DemoEndCard = DemoEndCard.new()
	card.next_name_key = "LEVEL_GRANARY"
	_host.get_tree().current_scene.add_child(card)
	await _wait(1.6)
	_expect(
		_host.get_viewport().gui_get_focus_owner() == card.wishlist_button(), "wishlist focused"
	)
	await _call("shot", "demo_end")
	card.queue_free()
	await _wait(0.3)


func _screen() -> ChapterScreen:
	return _host.get_tree().current_scene.find_child("ChapterScreen", true, false) as ChapterScreen


func _expect(condition: bool, what: String) -> void:
	if not condition:
		_host.call("fail", what)


func _call(method: String, value: Variant) -> void:
	await _host.call(method, value)


func _wait(seconds: float) -> void:
	await _host.get_tree().create_timer(seconds, true, false, true).timeout
