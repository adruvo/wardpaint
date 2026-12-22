class_name OrnamentPanel
extends PanelContainer
## A dark indigo panel whose white ornament border paints itself in 0.25 s when it opens
## (art bible "Menus and motion"): a zigzag band runs around the edge like a brush stroke,
## with small suns in the corners. Reduced motion shows it at once.

const PAINT_SECONDS: float = 0.25
const FILL: Color = Color(0.09, 0.12, 0.22, 0.94)
const LIME: Color = Color("f2eee3")
const STEP: float = 14.0
const DEPTH: float = 7.0

var _reveal: float = 0.0


func _ready() -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = FILL
	style.content_margin_left = 56
	style.content_margin_right = 56
	style.content_margin_top = 44
	style.content_margin_bottom = 44
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 18
	add_theme_stylebox_override(&"panel", style)
	_reveal = 1.0 if Juice.reduced_motion else 0.0


func _process(delta: float) -> void:
	if _reveal < 1.0:
		_reveal = minf(_reveal + delta / PAINT_SECONDS, 1.0)
		queue_redraw()


func _draw() -> void:
	var area: Rect2 = Rect2(Vector2.ZERO, size).grow(-14.0)
	var path: PackedVector2Array = _zigzag(area)
	var shown: int = int(path.size() * _reveal)
	if shown >= 2:
		draw_polyline(path.slice(0, shown), LIME, 2.5, true)
	draw_rect(area.grow(6.0), Color(LIME, 0.35 * _reveal), false, 1.5)
	if _reveal >= 1.0:
		for corner: Vector2 in [
			area.position,
			Vector2(area.end.x, area.position.y),
			area.end,
			Vector2(area.position.x, area.end.y)
		]:
			_sun(corner, 9.0)


## A zigzag that walks clockwise around the rectangle.
static func _zigzag(area: Rect2) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var corners: Array[Vector2] = [
		area.position,
		Vector2(area.end.x, area.position.y),
		area.end,
		Vector2(area.position.x, area.end.y),
		area.position
	]
	for side: int in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[side + 1]
		var length: float = a.distance_to(b)
		var steps: int = maxi(2, int(length / STEP))
		var inward: Vector2 = (b - a).normalized().orthogonal()
		for index: int in steps:
			var at: Vector2 = a.lerp(b, float(index) / steps)
			points.append(at + inward * (DEPTH if index % 2 == 1 else 0.0))
	points.append(area.position)
	return points


func _sun(center: Vector2, radius: float) -> void:
	for index: int in 8:
		var angle: float = TAU * index / 8.0
		draw_line(
			center + Vector2(cos(angle), sin(angle)) * radius * 0.35,
			center + Vector2(cos(angle), sin(angle)) * radius,
			LIME,
			2.0
		)
	draw_circle(center, radius * 0.25, LIME)
