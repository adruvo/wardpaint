class_name DemoEndCard
extends Control
## The card after the demo's last level (docs/gdd.md "Demo"): thanks, where the full game
## goes on (the run is already saved there, so a full install continues it), a button to
## the store page to wishlist the game and one back to the menu. Painted like the results
## card: the border paints itself, the sun stamp lands, then the buttons take focus.

signal back_requested

const STAMP_SECONDS: float = 0.5

## Name key of the level the full game continues at.
var next_name_key: String = ""

var _wishlist: Button
var _stamp: MotifIcon


func _ready() -> void:
	name = "DemoEndCard"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(Palette.BACKGROUND_DEEP, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: OrnamentPanel = OrnamentPanel.new()
	center.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 18)
	column.custom_minimum_size = Vector2(820, 0)
	panel.add_child(column)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 28)
	column.add_child(top)
	var heading: VBoxContainer = VBoxContainer.new()
	heading.add_theme_constant_override(&"separation", 6)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	var badge: PanelContainer = PanelContainer.new()
	badge.theme_type_variation = &"BadgePanel"
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	heading.add_child(badge)
	var badge_text: Label = Label.new()
	badge_text.text = "MENU_DEMO_BADGE"
	badge_text.theme_type_variation = &"SectionLabel"
	badge.add_child(badge_text)
	var title: Label = Label.new()
	title.text = "DEMO_END_TITLE"
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override(&"font_size", 80)
	title.add_theme_constant_override(&"line_spacing", -28)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_child(title)
	_stamp = MotifIcon.create(&"sun", ResultsCard.STAMP_PAINT, 170.0)
	_stamp.modulate.a = 0.0
	_stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_stamp)
	var text: Label = Label.new()
	text.text = tr("DEMO_END_TEXT") % tr(next_name_key)
	text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override(&"font_size", 34)
	column.add_child(text)
	var note: Label = Label.new()
	note.text = "DEMO_END_NOTE"
	note.theme_type_variation = &"DimLabel"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	column.add_child(gap)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 24)
	column.add_child(buttons)
	_wishlist = PauseMenu._button(buttons, "DEMO_END_WISHLIST", wishlist)
	_wishlist.theme_type_variation = &"PrimaryButton"
	PauseMenu._button(buttons, "DEMO_END_MENU", func() -> void: back_requested.emit())
	UiOverlay.focus(_wishlist)
	Juice.fade_in(self, 0.2)
	_land_stamp.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Audio.play_ui(&"ui_back")
		back_requested.emit()


## Opens the full game's store page (the Steam overlay, or the browser without it). Without
## Steam there is no store to open: a toast says so instead of nothing happening.
func wishlist() -> bool:
	var opened: bool = Platform.backend.open_store_page(GameConfig.STEAM_APP_ID)
	if not opened:
		Events.toast_requested.emit("DEMO_STORE_UNAVAILABLE")
	return opened


func wishlist_button() -> Button:
	return _wishlist


func _land_stamp() -> void:
	var wait: float = 0.05 if Juice.reduced_motion else STAMP_SECONDS
	await get_tree().create_timer(wait, true, false, true).timeout
	_stamp.modulate.a = 1.0
	_stamp.rotation = -0.2
	Audio.play_ui(&"results_stamp")
	Juice.pop(_stamp, 0.25, 1.6)
