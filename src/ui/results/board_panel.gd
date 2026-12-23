class_name BoardPanel
extends VBoxContainer
## The time trial board on the results card: the rank the time took and the rows around
## the player (the player's own row in the lantern accent). Says so when the time was not
## sent (implausible) or the board could not be reached.

const ROWS: int = 5

var board: TrialBoard

var _title: Label
var _status: Label
var _rows: GridContainer


func _ready() -> void:
	add_theme_constant_override(&"separation", 8)
	custom_minimum_size = Vector2(460, 0)
	_title = _label(30, Palette.TEXT_DIM)
	_title.text = "RESULTS_BOARD_ONLINE" if board.backend.is_online() else "RESULTS_BOARD_LOCAL"
	_status = _label(28, Palette.TEXT)
	_status.text = "RESULTS_BOARD_SENDING"
	_rows = GridContainer.new()
	_rows.columns = 3
	_rows.add_theme_constant_override(&"h_separation", 24)
	_rows.add_theme_constant_override(&"v_separation", 6)
	add_child(_rows)
	board.ranked.connect(_on_ranked)
	board.rows_ready.connect(_on_rows)


## The time was under a third of par: nothing was sent.
func refused() -> void:
	_status.text = "RESULTS_BOARD_REFUSED"
	_status.add_theme_color_override(&"font_color", Palette.negative())


func _on_ranked(rank: int, success: bool) -> void:
	if not success:
		_status.text = "RESULTS_BOARD_OFFLINE"
		return
	_status.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_status.text = tr("RESULTS_BOARD_RANK") % rank if rank > 0 else tr("RESULTS_BOARD_SENT")
	Juice.pop(_status)


func _on_rows(entries: Array[LeaderboardEntry], success: bool) -> void:
	if not success:
		return
	for child: Node in _rows.get_children():
		child.queue_free()
	for index: int in mini(entries.size(), ROWS):
		var entry: LeaderboardEntry = entries[index]
		var color: Color = Palette.ACCENT if entry.is_local_player else Palette.TEXT
		var shown_name: String = entry.player_name if entry.player_name != "" else "-"
		if entry.is_local_player and not board.backend.is_online():
			shown_name = tr("RESULTS_BOARD_YOU")
		_cell("%d." % entry.rank, color, HORIZONTAL_ALIGNMENT_RIGHT)
		_cell(shown_name.left(18), color, HORIZONTAL_ALIGNMENT_LEFT).size_flags_horizontal = (
			Control.SIZE_EXPAND_FILL
		)
		_cell(RunClock.format(entry.score), color, HORIZONTAL_ALIGNMENT_RIGHT)


func _cell(text: String, color: Color, align: HorizontalAlignment) -> Label:
	var cell: Label = Label.new()
	cell.text = text
	cell.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	cell.horizontal_alignment = align
	cell.add_theme_font_size_override(&"font_size", 28)
	cell.add_theme_color_override(&"font_color", color)
	_rows.add_child(cell)
	return cell


func _label(font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	add_child(label)
	return label
