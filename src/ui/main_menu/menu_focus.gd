class_name MenuFocus
extends Control
## The focus mark of the menu (art bible "Menus and motion"): a hand-painted white
## underline under the focused button and a small sun on its left. The mark slides to
## the next button in 0.12 s; with reduced motion it jumps.

const SLIDE_SECONDS: float = 0.12
const LIME: Color = Color("f2eee3")

var _focused: Control
var _shown: Rect2 = Rect2()
var _stroke: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().gui_focus_changed.connect(_on_focus)


func _on_focus(control: Control) -> void:
	if not control is Button or not is_ancestor_of_sibling(control):
		return
	if _focused == null or Juice.reduced_motion:
		_shown = Rect2()
	_focused = control
	_stroke = 0.0


func is_ancestor_of_sibling(control: Control) -> bool:
	return get_parent() != null and get_parent().is_ancestor_of(control)


## The mark follows the button every frame, so it stays on it while the menu slides in
## and lays itself out (the first focus comes before the layout is done).
func _process(delta: float) -> void:
	if not is_instance_valid(_focused) or not _focused.is_visible_in_tree():
		_shown = Rect2()
		queue_redraw()
		return
	var rect: Rect2 = _focused.get_global_rect()
	var target: Rect2 = Rect2(rect.position - global_position, rect.size)
	if _shown.size == Vector2.ZERO:
		_shown = target
	var weight: float = 1.0 if Juice.reduced_motion else minf(delta / SLIDE_SECONDS * 3.0, 1.0)
	_shown.position = _shown.position.lerp(target.position, weight)
	_shown.size = _shown.size.lerp(target.size, weight)
	_stroke = minf(_stroke + delta / 0.2, 1.0)
	queue_redraw()


func _draw() -> void:
	if _shown.size == Vector2.ZERO:
		return
	var left: Vector2 = Vector2(_shown.position.x + 18.0, _shown.end.y - 10.0)
	var length: float = (_shown.size.x - 36.0) * _stroke
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in 25:
		var t: float = index / 24.0
		var wobble: float = sin(t * 9.0) * 1.6 + sin(t * 23.0) * 0.8
		points.append(left + Vector2(length * t, wobble - t * 3.0))
	draw_polyline(points, LIME, 4.0, true)
	var sun: Vector2 = Vector2(_shown.position.x - 26.0, _shown.get_center().y)
	for index: int in 8:
		var angle: float = TAU * index / 8.0
		var ray: Vector2 = Vector2(cos(angle), sin(angle))
		draw_line(sun + ray * 6.0, sun + ray * 14.0, LIME, 2.5, true)
	draw_circle(sun, 4.5, LIME)
