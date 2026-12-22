class_name LanternMesh
extends RefCounted
## The lantern as a crafted object (art bible "Lighting"): a hexagonal iron cage that widens
## to the top, a base plate with a drip cone, a band round the middle of the glass, a
## stepped cap with a chimney and a hanging ring. The glass is a separate mesh inside the
## bars, so the bars cut its glow. Lantern space: the ring's top is near y = 0.1, the
## glass runs from GLASS_BOTTOM to GLASS_TOP.

const SIDES: int = 6
const GLASS_BOTTOM: float = -0.5
const GLASS_TOP: float = -0.16
const RADIUS_BOTTOM: float = 0.085
const RADIUS_TOP: float = 0.112
const BAR: float = 0.011
## The lowest point of the lantern (tip of the drip cone), for standing it on a post.
const FOOT: float = -0.58


## The iron parts as one mesh.
static func cage() -> SurfaceTool:
	var st: SurfaceTool = MeshKit.begin()
	_frustum(st, 0.125, GLASS_BOTTOM - 0.035, 0.125, GLASS_BOTTOM)
	_frustum(st, 0.11, GLASS_BOTTOM - 0.035, 0.03, FOOT)
	_ring(st, GLASS_BOTTOM + 0.004, RADIUS_BOTTOM + BAR)
	_ring(st, lerpf(GLASS_BOTTOM, GLASS_TOP, 0.55), lerpf(RADIUS_BOTTOM, RADIUS_TOP, 0.55) + BAR)
	_ring(st, GLASS_TOP, RADIUS_TOP + BAR)
	for index: int in SIDES:
		var angle: float = TAU * index / SIDES
		var low: Vector3 = _at(angle, RADIUS_BOTTOM + BAR, GLASS_BOTTOM)
		var high: Vector3 = _at(angle, RADIUS_TOP + BAR, GLASS_TOP)
		MeshKit.log_piece(st, low, high, BAR, 0.0, 0.0, 0, Vector3.ZERO)
	_frustum(st, 0.15, GLASS_TOP, 0.15, GLASS_TOP + 0.025)
	_frustum(st, 0.15, GLASS_TOP + 0.025, 0.07, GLASS_TOP + 0.09)
	_frustum(st, 0.07, GLASS_TOP + 0.09, 0.03, GLASS_TOP + 0.13)
	_frustum(st, 0.026, GLASS_TOP + 0.13, 0.026, GLASS_TOP + 0.19)
	_frustum(st, 0.04, GLASS_TOP + 0.19, 0.0, GLASS_TOP + 0.21)
	var hook: float = GLASS_TOP + 0.26
	for index: int in 10:
		var a: float = TAU * index / 10.0
		var b: float = TAU * (index + 1) / 10.0
		var pa: Vector3 = Vector3(cos(a) * 0.045, hook + sin(a) * 0.045, 0.0)
		var pb: Vector3 = Vector3(cos(b) * 0.045, hook + sin(b) * 0.045, 0.0)
		MeshKit.log_piece(st, pa, pb, 0.007, 0.0, 0.0, 0, Vector3.ZERO)
	return st


## The six panes, uv 0..1 across and up each pane (the glass shader's falloff uses it).
static func glass() -> SurfaceTool:
	var st: SurfaceTool = MeshKit.begin()
	for index: int in SIDES:
		var a: float = TAU * index / SIDES
		var b: float = TAU * (index + 1) / SIDES
		var corners: Array[Vector3] = [
			_at(a, RADIUS_BOTTOM, GLASS_BOTTOM),
			_at(b, RADIUS_BOTTOM, GLASS_BOTTOM),
			_at(b, RADIUS_TOP, GLASS_TOP),
			_at(a, RADIUS_TOP, GLASS_TOP),
		]
		var uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		_quad(st, corners, uvs)
	return st


## A hexagonal frustum from radius r0 at y0 to r1 at y1, with flat caps.
static func _frustum(st: SurfaceTool, r0: float, y0: float, r1: float, y1: float) -> void:
	var uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	var low: Vector3 = Vector3(0.0, y0, 0.0)
	var high: Vector3 = Vector3(0.0, y1, 0.0)
	for index: int in SIDES:
		var a: float = TAU * index / SIDES
		var b: float = TAU * (index + 1) / SIDES
		_quad(st, [_at(a, r0, y0), _at(b, r0, y0), _at(b, r1, y1), _at(a, r1, y1)], uvs)
		_triangle(st, [low, _at(a, r0, y0), _at(b, r0, y0)], Vector3.DOWN)
		_triangle(st, [high, _at(a, r1, y1), _at(b, r1, y1)], Vector3.UP)


## A flat hexagonal band (iron strap) round the glass at a height.
static func _ring(st: SurfaceTool, y: float, radius: float) -> void:
	for index: int in SIDES:
		var a: Vector3 = _at(TAU * index / SIDES, radius, y)
		var b: Vector3 = _at(TAU * (index + 1) / SIDES, radius, y)
		MeshKit.log_piece(st, a, b, BAR * 0.9, 0.0, 0.0, 0, Vector3.ZERO)


## A side quad facing away from the lantern's axis.
static func _quad(st: SurfaceTool, corners: Array[Vector3], uvs: Array[Vector2]) -> void:
	var middle: Vector3 = (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25
	var outward: Vector3 = Vector3(middle.x, 0.0, middle.z).normalized()
	var normal: Vector3 = (corners[1] - corners[0]).cross(corners[3] - corners[0]).normalized()
	if normal.dot(outward) < 0.0:
		normal = -normal
	for corner: int in _wound([0, 1, 2, 0, 2, 3], corners, normal):
		st.set_normal(normal)
		st.set_uv(uvs[corner])
		st.set_uv2(Vector2.ZERO)
		st.add_vertex(corners[corner])


static func _triangle(st: SurfaceTool, points: Array[Vector3], facing: Vector3) -> void:
	for corner: int in _wound([0, 1, 2], points, facing):
		st.set_normal(facing)
		st.set_uv(Vector2(points[corner].x, points[corner].z) * 4.0)
		st.set_uv2(Vector2.ZERO)
		st.add_vertex(points[corner])


## Godot draws clockwise triangles as front faces: flips the order when needed so the
## triangles are seen from the side the normal points to.
static func _wound(order: Array[int], points: Array[Vector3], facing: Vector3) -> Array[int]:
	var first: Vector3 = points[order[0]]
	var turn: Vector3 = (points[order[1]] - first).cross(points[order[2]] - first)
	if turn.dot(facing) <= 0.0:
		return order
	var flipped: Array[int] = []
	for start: int in range(0, order.size(), 3):
		flipped.append_array([order[start], order[start + 2], order[start + 1]])
	return flipped


static func _at(angle: float, radius: float, y: float) -> Vector3:
	return Vector3(cos(angle) * radius, y, sin(angle) * radius)
