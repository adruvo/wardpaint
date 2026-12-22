class_name DamageArcs
extends Control
## Red arcs at the screen edge pointing to where damage came from (art bible "HUD").
## Shape and position carry the meaning; the colour follows the colour-safe palette.

const LIFE: float = 1.1

var camera: Camera3D
var _arcs: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func add(from: Vector3, amount: float) -> void:
	_arcs.append({"from": from, "life": LIFE, "strength": clampf(amount / 25.0, 0.4, 1.0)})


func _process(delta: float) -> void:
	for arc: Dictionary in _arcs:
		var life: float = arc["life"]
		arc["life"] = life - delta
	_arcs = _arcs.filter(func(arc: Dictionary) -> bool: return arc["life"] > 0.0)
	queue_redraw()


func _draw() -> void:
	if camera == null:
		return
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.42
	for arc: Dictionary in _arcs:
		var from: Vector3 = arc["from"]
		var local: Vector3 = camera.global_transform.affine_inverse() * from
		var angle: float = atan2(local.x, -local.z) - PI * 0.5
		var life: float = arc["life"]
		var strength: float = arc["strength"]
		var color: Color = Palette.negative()
		color.a = clampf(life / LIFE, 0.0, 1.0) * strength
		draw_arc(center, radius, angle - 0.32, angle + 0.32, 24, color, 14.0 * strength + 6.0)
