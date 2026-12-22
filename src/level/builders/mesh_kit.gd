class_name MeshKit
extends RefCounted
## Small mesh pieces written into a SurfaceTool: round logs, boxes, triangles. UV is
## metres (u along the piece, v up), so the wood and ornament shaders keep their scale.

const LOG_SIDES: int = 10


## A round log from a to b (horizontal). u0 is the wall coordinate at a, so ornaments
## continue across logs; uv2 = (wall row, 1 on the outward half, 0 inside).
static func log_piece(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	radius: float,
	u0: float,
	base_y: float,
	row: int,
	outward: Vector3
) -> void:
	var axis: Vector3 = (b - a).normalized()
	var length: float = a.distance_to(b)
	var reference: Vector3 = Vector3.UP if absf(axis.y) < 0.9 else Vector3.BACK
	var side: Vector3 = reference.cross(axis).normalized()
	var other: Vector3 = axis.cross(side).normalized()
	for index: int in LOG_SIDES:
		var angle_a: float = TAU * index / LOG_SIDES
		var angle_b: float = TAU * (index + 1) / LOG_SIDES
		var na: Vector3 = side * cos(angle_a) + other * sin(angle_a)
		var nb: Vector3 = side * cos(angle_b) + other * sin(angle_b)
		var quad: Array[Vector3] = [
			a + na * radius, b + na * radius, b + nb * radius, a + nb * radius
		]
		var normals: Array[Vector3] = [na, na, nb, nb]
		var along: Array[float] = [0.0, length, length, 0.0]
		for corner: int in [0, 1, 2, 0, 2, 3]:
			var point: Vector3 = quad[corner]
			var normal: Vector3 = normals[corner]
			st.set_normal(normal)
			st.set_uv(Vector2(u0 + along[corner], point.y - base_y))
			st.set_uv2(Vector2(float(row), 1.0 if normal.dot(outward) > 0.2 else 0.0))
			st.add_vertex(point)
	_cap(st, a, -axis, side, other, radius, row)
	_cap(st, b, axis, side, other, radius, row)


static func _cap(
	st: SurfaceTool,
	center: Vector3,
	facing: Vector3,
	side: Vector3,
	other: Vector3,
	radius: float,
	row: int
) -> void:
	for index: int in LOG_SIDES:
		var angle_a: float = TAU * index / LOG_SIDES
		var angle_b: float = TAU * (index + 1) / LOG_SIDES
		var pa: Vector3 = center + (side * cos(angle_a) + other * sin(angle_a)) * radius
		var pb: Vector3 = center + (side * cos(angle_b) + other * sin(angle_b)) * radius
		var flip: bool = facing.dot(side.cross(other)) >= 0.0
		var ordered: Array[Vector3] = [center, pa, pb]
		if flip:
			ordered = [center, pb, pa]
		for point: Vector3 in ordered:
			st.set_normal(facing)
			st.set_uv(Vector2((point - center).dot(side) * 3.0, (point - center).dot(other) * 3.0))
			st.set_uv2(Vector2(float(row), 0.0))
			st.add_vertex(point)


## An axis-aligned box in the frame of xform (size around the origin).
static func box(st: SurfaceTool, xform: Transform3D, size: Vector3, row: int = 0) -> void:
	var half: Vector3 = size * 0.5
	var faces: Array[Array] = [
		[Vector3.RIGHT, Vector3.BACK, Vector3.UP],
		[Vector3.LEFT, Vector3.FORWARD, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK],
		[Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
		[Vector3.BACK, Vector3.LEFT, Vector3.UP],
		[Vector3.FORWARD, Vector3.RIGHT, Vector3.UP],
	]
	for face: Array in faces:
		var normal: Vector3 = face[0]
		var u_axis: Vector3 = face[1]
		var v_axis: Vector3 = face[2]
		var center: Vector3 = normal * (half * normal.abs()).length()
		var u_half: float = (half * u_axis.abs()).length()
		var v_half: float = (half * v_axis.abs()).length()
		var corners: Array[Vector2] = [
			Vector2(-1, -1),
			Vector2(1, -1),
			Vector2(1, 1),
			Vector2(-1, -1),
			Vector2(1, 1),
			Vector2(-1, 1)
		]
		var world_normal: Vector3 = (xform.basis * normal).normalized()
		for corner: Vector2 in corners:
			var local: Vector3 = center + u_axis * u_half * corner.x + v_axis * v_half * corner.y
			st.set_normal(world_normal)
			st.set_uv(Vector2(u_half * (corner.x + 1.0), v_half * (corner.y + 1.0)))
			st.set_uv2(Vector2(float(row), 0.0))
			st.add_vertex(xform * local)


## One triangle with a flat normal; uv from the given 2D coordinates.
static func triangle(
	st: SurfaceTool, points: Array[Vector3], uvs: Array[Vector2], row: int, outward: float
) -> void:
	var normal: Vector3 = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	for index: int in 3:
		st.set_normal(normal)
		st.set_uv(uvs[index])
		st.set_uv2(Vector2(float(row), outward))
		st.add_vertex(points[index])


static func begin() -> SurfaceTool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func finish(st: SurfaceTool, material: Material) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var arrays: Array = st.commit_to_arrays()
	if arrays.size() <= Mesh.ARRAY_VERTEX or not arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
		return mesh
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if vertices.is_empty():
		return mesh
	st.generate_tangents()
	mesh = st.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, material)
	return mesh
