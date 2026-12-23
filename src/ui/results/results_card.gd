class_name ResultsCard
extends Control
## The card after a level (art bible "Menus and motion"): time, par, kills, secrets,
## sketch and deaths count up one after another with a brush tick; the level's motif
## stamps on the card when par or all secrets were reached. Continue goes to the menu.

signal continue_requested
signal retry_requested

const COUNT_SECONDS: float = 0.45
const ATLAS: Texture2D = preload("res://assets/textures/ornament/ornament_atlas.png")
const ICON_SHADER: Shader = preload("res://assets/shaders/ornament_icon.gdshader")

var rows: Array[Array] = []
var title_key: String = ""
var stamped: bool = false
var new_best: bool = false
## The time trial's board; null after a campaign level.
var board: TrialBoard

var _values: Array[Label] = []
var _continue: Button
var _stamp: TextureRect
var _board_panel: BoardPanel


func _ready() -> void:
	name = "ResultsCard"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.06, 0.7)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: OrnamentPanel = OrnamentPanel.new()
	center.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	column.custom_minimum_size = Vector2(640, 0)
	panel.add_child(column)
	var heading: HBoxContainer = HBoxContainer.new()
	column.add_child(heading)
	var title: Label = Label.new()
	title.text = title_key
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override(&"font_size", 96)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override(&"separation", 56)
	column.add_child(body)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 60)
	grid.add_theme_constant_override(&"v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	if board != null:
		body.add_child(VSeparator.new())
		_board_panel = BoardPanel.new()
		_board_panel.board = board
		body.add_child(_board_panel)
	for row: Array in rows:
		var name_label: Label = Label.new()
		name_label.text = str(row[0])
		name_label.add_theme_font_size_override(&"font_size", 32)
		name_label.add_theme_color_override(&"font_color", Color("aeb8c6"))
		grid.add_child(name_label)
		var value: Label = Label.new()
		value.text = ""
		value.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		value.add_theme_font_size_override(&"font_size", 36)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(value)
		_values.append(value)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 24)
	column.add_child(buttons)
	_continue = PauseMenu._button(
		buttons, "RESULTS_CONTINUE", func() -> void: continue_requested.emit()
	)
	PauseMenu._button(buttons, "RESULTS_RETRY", func() -> void: retry_requested.emit())
	_stamp = TextureRect.new()
	_stamp.texture = PlaceholderTexture2D.new()
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = ICON_SHADER
	material.set_shader_parameter(&"atlas", ATLAS)
	material.set_shader_parameter(&"paint", Color(0.85, 0.22, 0.2, 0.85))
	_stamp.material = material
	_stamp.custom_minimum_size = Vector2(150, 150)
	_stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stamp.pivot_offset = Vector2(75, 75)
	_stamp.modulate.a = 0.0
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(_stamp)
	UiOverlay.focus(_continue)
	_count_up.call_deferred()


## The time trial's time was implausible and not sent to the board.
func board_refused() -> void:
	if _board_panel != null:
		_board_panel.refused()


func _count_up() -> void:
	for index: int in rows.size():
		var target: String = str(rows[index][1])
		await (
			get_tree()
			. create_timer(COUNT_SECONDS if not Juice.reduced_motion else 0.05, true, false, true)
			. timeout
		)
		_values[index].text = target
		Audio.play_ui(&"results_tick")
		Juice.pop(_values[index])
	if stamped:
		await get_tree().create_timer(0.3, true, false, true).timeout
		_stamp.modulate.a = 1.0
		_stamp.rotation = -0.2
		Audio.play_ui(&"results_stamp")
		Juice.pop(_stamp, 0.25, 1.6)
