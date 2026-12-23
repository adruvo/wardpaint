class_name ChapterScreen
extends Control
## The chapter screen of the main menu: the playable levels of a chapter in order with their
## records (best time, secrets found of three, the par stamp). A finished level can be played
## again, and so can the one after it; its time trial opens once the level was finished
## (gdd "Time trial"). A level not reached yet shows locked. Levels whose layout is not in
## this build are not listed (Campaign). Up and down move through the levels, left and right
## between a level and its time trial, LB/RB or Q/E switch chapters when there are more.
##
##   var screen := ChapterScreen.create(CampaignFlow.current(), CampaignFlow.records())
##   UiOverlay.open(content, screen, self)
##   screen.level_chosen.connect(...)

signal level_chosen(level_id: StringName)
signal trial_chosen(level_id: StringName)
signal closed

const NAME_WIDTH: float = 520.0
const ROW_HEIGHT: float = 72.0
const STAMP_SIDE: float = 52.0
const STAMP_FAINT: Color = Color(0.68, 0.72, 0.78, 0.22)

var campaign: Campaign
var records: Dictionary = {}
## Index into the campaign's shown chapters.
var page: int = 0

var _title: Label
var _pager: Label
var _grid: GridContainer
var _level_buttons: Array[Button] = []
var _trial_buttons: Dictionary[StringName, Button] = {}
var _done: bool = false


static func create(level_campaign: Campaign, level_records: Dictionary) -> ChapterScreen:
	var screen: ChapterScreen = ChapterScreen.new()
	screen.campaign = level_campaign
	screen.records = level_records
	return screen


func _ready() -> void:
	name = "ChapterScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_DEEP, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: OrnamentPanel = OrnamentPanel.new()
	center.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 22)
	panel.add_child(column)
	var heading: HBoxContainer = HBoxContainer.new()
	column.add_child(heading)
	_title = Label.new()
	_title.theme_type_variation = &"HeaderLabel"
	_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_title)
	_pager = Label.new()
	_pager.theme_type_variation = &"DimLabel"
	_pager.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_pager.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(_pager)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override(&"h_separation", 36)
	_grid.add_theme_constant_override(&"v_separation", 12)
	column.add_child(_grid)
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	column.add_child(gap)
	var hints: HintBar = HintBar.new()
	hints.set_hints([&"ui_accept", &"ui_cancel"], ["HINT_SELECT", "HINT_BACK"])
	column.add_child(hints)
	show_page(page)
	Juice.fade_in(self, 0.14)


func _unhandled_input(event: InputEvent) -> void:
	# The menu opens its dialogs over this screen with the screen itself blocked.
	if focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Audio.play_ui(&"ui_back")
		close()
	elif event.is_action_pressed(&"ui_tab_next") or event.is_action_pressed(&"ui_tab_prev"):
		var count: int = campaign.shown_chapters().size()
		if count > 1:
			get_viewport().set_input_as_handled()
			var step: int = 1 if event.is_action_pressed(&"ui_tab_next") else -1
			show_page(wrapi(page + step, 0, count))


func close() -> void:
	if _done:
		return
	_done = true
	UiOverlay.close(self)
	closed.emit()


## Lists the chapter at index (of the shown chapters) and focuses its first open level.
func show_page(index: int) -> void:
	var chapters: Array[ChapterDef] = campaign.shown_chapters()
	page = clampi(index, 0, maxi(chapters.size() - 1, 0))
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_level_buttons.clear()
	_trial_buttons.clear()
	if chapters.is_empty():
		return
	var chapter: ChapterDef = chapters[page]
	_title.text = tr("CHAPTER_TITLE") % chapter.number
	_pager.text = "%d / %d" % [page + 1, chapters.size()] if chapters.size() > 1 else ""
	_head_row()
	var finished: Array[StringName] = finished_levels()
	for level_id: StringName in campaign.levels_of(chapter):
		_level_row(chapter, level_id, finished)
	_link_focus()
	if not _level_buttons.is_empty():
		UiOverlay.focus(_level_buttons[0])


## The levels with a finished record.
func finished_levels() -> Array[StringName]:
	var result: Array[StringName] = []
	for key: Variant in records:
		var record: Variant = records[key]
		if key is String and record is Dictionary:
			var data: Dictionary = record
			if data.get("finished", false) == true:
				result.append(StringName(str(key)))
	return result


## The button that starts a level (tests and the scripted runs press it), null when locked.
func level_button(level_id: StringName) -> Button:
	for button: Button in _level_buttons:
		if _level_of(button) == level_id:
			return button
	return null


func trial_button(level_id: StringName) -> Button:
	if _trial_buttons.has(level_id):
		return _trial_buttons[level_id]
	return null


static func _level_of(button: Button) -> StringName:
	var level: Variant = button.get_meta(&"level", &"")
	if level is StringName:
		var level_id: StringName = level
		return level_id
	return &""


func _head_row() -> void:
	for key: String in ["", "CHAPTER_LEVEL", "RESULTS_BEST", "RESULTS_SECRETS", "RESULTS_PAR", ""]:
		var label: Label = Label.new()
		label.text = key
		label.theme_type_variation = &"SectionLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if key == "CHAPTER_LEVEL":
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_grid.add_child(label)


func _level_row(chapter: ChapterDef, level_id: StringName, finished: Array[StringName]) -> void:
	var record: Dictionary = _record(level_id)
	var number: Label = Label.new()
	number.text = str(chapter.levels.find(level_id) + 1)
	number.theme_type_variation = &"AccentLabel"
	number.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_grid.add_child(number)
	var key: String = chapter.name_key_of(level_id)
	if campaign.open(level_id, finished):
		var button: Button = Button.new()
		button.name = String(level_id).to_pascal_case()
		button.text = key
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(NAME_WIDTH, ROW_HEIGHT)
		button.set_meta(&"level", level_id)
		button.pressed.connect(func() -> void: level_chosen.emit(level_id))
		_grid.add_child(button)
		_level_buttons.append(button)
	else:
		var locked: Label = Label.new()
		locked.text = key
		locked.custom_minimum_size = Vector2(NAME_WIDTH, ROW_HEIGHT)
		locked.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		locked.add_theme_color_override(&"font_color", Color(Palette.TEXT_DIM, 0.55))
		_grid.add_child(locked)
	var best: int = int(LevelData.num(record, "best_time_ms", 0.0)) if not record.is_empty() else 0
	_grid.add_child(_value(RunClock.format(best) if best > 0 else "-"))
	var secrets: Variant = record.get("secrets", [])
	var found: int = 0
	if secrets is Array:
		var list: Array = secrets
		found = list.size()
	_grid.add_child(_value("%d / %d" % [found, LevelRunner.SECRET_TOTAL]))
	var beaten: bool = record.get("par_beaten", false) == true
	_grid.add_child(_par_stamp(beaten))
	_grid.add_child(_trial_cell(level_id, finished))


func _record(level_id: StringName) -> Dictionary:
	var record: Variant = records.get(String(level_id), {})
	if record is Dictionary:
		var data: Dictionary = record
		return data
	return {}


func _value(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(150, 0)
	label.add_theme_font_size_override(&"font_size", 34)
	return label


## The level's motif stamped in folk red when par was beaten, a faint outline before.
func _par_stamp(beaten: bool) -> Control:
	var holder: CenterContainer = CenterContainer.new()
	var paint: Color = ResultsCard.STAMP_PAINT if beaten else STAMP_FAINT
	var stamp: MotifIcon = MotifIcon.create(&"sun", paint, STAMP_SIDE)
	stamp.rotation = -0.2 if beaten else 0.0
	holder.add_child(stamp)
	return holder


func _trial_cell(level_id: StringName, finished: Array[StringName]) -> Control:
	if campaign.trial_open(level_id, finished):
		var button: Button = Button.new()
		button.name = String(level_id).to_pascal_case() + "Trial"
		button.text = "MENU_TIME_TRIAL"
		button.theme_type_variation = &"SmallButton"
		button.custom_minimum_size = Vector2(320, ROW_HEIGHT - 12.0)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(func() -> void: trial_chosen.emit(level_id))
		_trial_buttons[level_id] = button
		return button
	var note: Label = Label.new()
	if campaign.trial_in_full_game(level_id):
		note.text = "CHAPTER_TRIAL_FULL_GAME"
	elif finished.has(level_id) or campaign.open(level_id, finished):
		note.text = "CHAPTER_TRIAL_LOCKED"
	else:
		note.text = "CHAPTER_LOCKED"
	note.theme_type_variation = &"DimLabel"
	note.custom_minimum_size = Vector2(320, 0)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return note


## Up and down walk the level buttons (and the trial buttons among themselves where both
## rows have one), left and right go between a level and its time trial.
func _link_focus() -> void:
	for index: int in _level_buttons.size():
		var button: Button = _level_buttons[index]
		var above: Button = _level_buttons[index - 1] if index > 0 else button
		var below: Button = (
			_level_buttons[index + 1] if index + 1 < _level_buttons.size() else button
		)
		button.focus_neighbor_top = button.get_path_to(above)
		button.focus_neighbor_bottom = button.get_path_to(below)
		button.focus_previous = button.focus_neighbor_top
		button.focus_next = button.focus_neighbor_bottom
		var trial: Button = trial_button(_level_of(button))
		button.focus_neighbor_left = button.get_path_to(button)
		button.focus_neighbor_right = button.get_path_to(trial if trial != null else button)
		if trial == null:
			continue
		var trial_above: Button = trial_button(_level_of(above))
		var trial_below: Button = trial_button(_level_of(below))
		trial.focus_neighbor_top = trial.get_path_to(trial_above if trial_above != null else above)
		trial.focus_neighbor_bottom = trial.get_path_to(
			trial_below if trial_below != null else below
		)
		trial.focus_neighbor_left = trial.get_path_to(button)
		trial.focus_neighbor_right = trial.get_path_to(trial)
