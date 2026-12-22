class_name Terrain
extends RefCounted
## The ground of a level as a height grid: gentle snow noise, flats under houses and yards,
## a stream bed, hills rising at the edges. Builders ask it for heights; it makes the snow
## mesh (trodden paths in vertex colour) and the height map collider.
##
## Layout fields ("terrain"): origin [x, z], size [w, d], seed, edge (hill height at the
## border), edge_width, flats [{at, radius, height}], paths [[[x, z], ...]], stream
## {points, width, depth}.

const CELL: float = 1.0
const SNOW_SHADER: Shader = preload("res://assets/shaders/snow.gdshader")

var origin: Vector2 = Vector2.ZERO
var columns: int = 2
var rows: int = 2
var heights: PackedFloat32Array = PackedFloat32Array()
var trodden: PackedFloat32Array = PackedFloat32Array()
var stream: PackedVector3Array = PackedVector3Array()
var stream_width: float = 0.0
var stream_depth: float = 0.0


static func from_layout(data: Dictionary) -> Terrain:
	var terrain: Terrain = Terrain.new()
	var corner: Vector3 = LevelData.vec3(data, "origin", Vector3(-50, 0, -50))
	var size: Vector3 = LevelData.vec3(data, "size", Vector3(100, 0, 100))
	terrain.origin = Vector2(corner.x, corner.z)
	terrain.columns = int(size.x / CELL) + 1
	terrain.rows = int(size.z / CELL) + 1
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = int(LevelData.num(data, "seed", 1.0))
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	var edge: float = LevelData.num(data, "edge", 6.0)
	var edge_width: float = LevelData.num(data, "edge_width", 14.0)
	var flats: Array[Dictionary] = LevelData.list(data, "flats")
	var paths: Array[PackedVector3Array] = []
	var raw_paths: Variant = data.get("paths", [])
	if raw_paths is Array:
		var path_list: Array = raw_paths
		for raw: Variant in path_list:
			paths.append(LevelData.points({"p": raw}, "p"))
	var stream_data: Dictionary = LevelData.dict(data, "stream")
	terrain.stream = LevelData.points(stream_data, "points")
	terrain.stream_width = LevelData.num(stream_data, "width", 0.0)
	terrain.stream_depth = LevelData.num(stream_data, "depth", 0.0)
	terrain.heights.resize(terrain.columns * terrain.rows)
	terrain.trodden.resize(terrain.columns * terrain.rows)
	for row: int in terrain.rows:
		for column: int in terrain.columns:
			var point: Vector2 = terrain.origin + Vector2(column, row) * CELL
			var height: float = noise.get_noise_2dv(point) * 0.6
			var border: float = minf(
				minf(column * CELL, (terrain.columns - 1 - column) * CELL),
				minf(row * CELL, (terrain.rows - 1 - row) * CELL)
			)
			var rise: float = 1.0 - clampf(border / edge_width, 0.0, 1.0)
			height += edge * rise * rise * (0.8 + 0.4 * noise.get_noise_2dv(point * 3.1))
			for flat: Dictionary in flats:
				var at: Vector3 = LevelData.vec3(flat, "at")
				var radius: float = LevelData.num(flat, "radius", 5.0)
				var distance: float = point.distance_to(Vector2(at.x, at.z))
				var share: float = 1.0 - smoothstep(radius, radius + 3.0, distance)
				height = lerpf(height, LevelData.num(flat, "height", 0.0), share)
			var near_stream: float = terrain._stream_distance(point)
			if terrain.stream_width > 0.0:
				var carve: float = (
					1.0
					- smoothstep(
						terrain.stream_width * 0.5, terrain.stream_width * 0.5 + 2.0, near_stream
					)
				)
				height = lerpf(height, -terrain.stream_depth, carve)
			var path_share: float = 0.0
			for path: PackedVector3Array in paths:
				var distance_to_path: float = _polyline_distance(path, point)
				path_share = maxf(path_share, 1.0 - smoothstep(0.8, 2.2, distance_to_path))
			terrain.heights[row * terrain.columns + column] = height
			terrain.trodden[row * terrain.columns + column] = path_share
	return terrain


## Bilinear height of the snow at a point.
func height_at(x: float, z: float) -> float:
	var local: Vector2 = (Vector2(x, z) - origin) / CELL
	var column: int = clampi(floori(local.x), 0, columns - 2)
	var row: int = clampi(floori(local.y), 0, rows - 2)
	var fx: float = clampf(local.x - column, 0.0, 1.0)
	var fz: float = clampf(local.y - row, 0.0, 1.0)
	var a: float = heights[row * columns + column]
	var b: float = heights[row * columns + column + 1]
	var c: float = heights[(row + 1) * columns + column]
	var d: float = heights[(row + 1) * columns + column + 1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz)


func build_mesh() -> MeshInstance3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in rows:
		for column: int in columns:
			var index: int = row * columns + column
			var point: Vector3 = Vector3(
				origin.x + column * CELL, heights[index], origin.y + row * CELL
			)
			st.set_color(Color(trodden[index], 0.0, 0.0))
			st.set_uv(Vector2(point.x, point.z))
			st.add_vertex(point)
	for row: int in rows - 1:
		for column: int in columns - 1:
			var a: int = row * columns + column
			var b: int = a + 1
			var c: int = a + columns
			var d: int = c + 1
			for index: int in [a, b, d, a, d, c]:
				st.add_index(index)
	st.generate_normals()
	st.generate_tangents()
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SNOW_SHADER
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, material)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "Snow"
	instance.mesh = mesh
	return instance


func build_body() -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Ground"
	body.set_meta(&"matter", Matter.Kind.SNOW)
	var shape: HeightMapShape3D = HeightMapShape3D.new()
	shape.map_width = columns
	shape.map_depth = rows
	shape.map_data = heights
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	var size: Vector2 = Vector2(columns - 1, rows - 1) * CELL
	collision.position = Vector3(origin.x + size.x * 0.5, 0.0, origin.y + size.y * 0.5)
	body.add_child(collision)
	return body


func _stream_distance(point: Vector2) -> float:
	if stream.size() < 2:
		return INF
	return _polyline_distance(stream, point)


static func _polyline_distance(line: PackedVector3Array, point: Vector2) -> float:
	var best: float = INF
	for index: int in line.size() - 1:
		var a: Vector2 = Vector2(line[index].x, line[index].z)
		var b: Vector2 = Vector2(line[index + 1].x, line[index + 1].z)
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, a, b)
		best = minf(best, closest.distance_to(point))
	return best
