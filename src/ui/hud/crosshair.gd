class_name Crosshair
extends Control
## The centre mark (six shapes, five colours, size, opacity and outline from the settings)
## with the hit marker around it: four short white strokes on a hit, a larger warm cross on
## a kill. The always-on centre dot (motion comfort) is drawn on top when it is chosen.

const COLORS: Array[Color] = [
	Color("f2eee3"), Color("ffe08a"), Color("7ff2d0"), Color("ff6fb0"), Color("4cc9f0")
]
const OUTLINE_COLOR: Color = Color(0.0, 0.0, 0.0, 0.7)
const CENTRE_DOT_RADIUS: float = 2.5

var _hit: float = 0.0
var _kill: float = 0.0
var _weak: bool = false
var _outline: Color = OUTLINE_COLOR


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)


func hit(weak_point: bool) -> void:
	_hit = 1.0
	_weak = weak_point


func kill() -> void:
	_kill = 1.0


func _process(delta: float) -> void:
	_hit = move_toward(_hit, 0.0, delta * 6.0)
	_kill = move_toward(_kill, 0.0, delta * 3.0)
	queue_redraw()


func _draw() -> void:
	var options: SettingsData = Settings.data
	var size: float = 10.0 * options.crosshair_size
	var color: Color = COLORS[clampi(options.crosshair_color, 0, COLORS.size() - 1)]
	color.a = options.crosshair_opacity
	_outline = OUTLINE_COLOR if options.crosshair_outline else Color.TRANSPARENT
	_outline.a *= options.crosshair_opacity
	match Settings.data.crosshair_shape:
		0:
			_dot(size * 0.28, color)
		1:
			_cross(size, size * 0.35, color)
		2:
			draw_arc(Vector2.ZERO, size, 0.0, TAU, 32, _outline, 4.0)
			draw_arc(Vector2.ZERO, size, 0.0, TAU, 32, color, 2.0)
		3:
			_cross(size, size * 0.45, color)
			_dot(size * 0.18, color)
		4:
			var points: PackedVector2Array = [
				Vector2(-size, size * 0.6), Vector2.ZERO, Vector2(size, size * 0.6)
			]
			draw_polyline(points, _outline, 4.0)
			draw_polyline(points, color, 2.0)
		_:
			for index: int in 6:
				var angle: float = TAU * index / 6.0
				_dot_at(Vector2(cos(angle), sin(angle)) * size * 0.8, size * 0.14, color)
			_dot(size * 0.16, color)
	if options.centre_dot:
		draw_circle(Vector2.ZERO, CENTRE_DOT_RADIUS + 1.5, OUTLINE_COLOR)
		draw_circle(Vector2.ZERO, CENTRE_DOT_RADIUS, COLORS[0])
	if _hit > 0.0:
		var reach: float = size * 1.6
		var hit_color: Color = Color(1.0, 0.82, 0.5, _hit) if _weak else Color(1, 1, 1, _hit)
		for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(corner * reach, corner * (reach + 8.0), hit_color, 3.0)
	if _kill > 0.0:
		var arm: float = size * (2.2 + (1.0 - _kill) * 0.8)
		var kill_color: Color = Color(1.0, 0.7, 0.3, _kill)
		draw_line(Vector2(-arm, -arm), Vector2(-arm * 0.45, -arm * 0.45), kill_color, 4.0)
		draw_line(Vector2(arm, arm), Vector2(arm * 0.45, arm * 0.45), kill_color, 4.0)
		draw_line(Vector2(arm, -arm), Vector2(arm * 0.45, -arm * 0.45), kill_color, 4.0)
		draw_line(Vector2(-arm, arm), Vector2(-arm * 0.45, arm * 0.45), kill_color, 4.0)


func _dot(radius: float, color: Color) -> void:
	_dot_at(Vector2.ZERO, radius, color)


func _dot_at(at: Vector2, radius: float, color: Color) -> void:
	if _outline.a > 0.0:
		draw_circle(at, radius + 1.5, _outline)
	draw_circle(at, radius, color)


func _cross(size: float, gap: float, color: Color) -> void:
	for direction: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(direction * gap, direction * size, _outline, 4.0)
		draw_line(direction * gap, direction * size, color, 2.0)
