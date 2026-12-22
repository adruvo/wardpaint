class_name Terrain
extends RefCounted
## The ground of a level as a height grid: gentle snow noise, hills, wind drifts, flats under
## houses and yards, stream beds, hills rising at the edges. Builders ask it for heights; it
## makes the snow mesh (trodden paths in vertex colour) and the height map collider.
##
## Layout fields ("terrain"): origin [x, z], size [w, d], seed, edge (hill height at the
## border), edge_width, hills [{at, radius, height}], drifts [{from, to, width, height}],
## flats [{at, radius, height}], paths [[[x, z], ...]], streams [{points, width, depth, ice}].
## Every feature touches only the cells within its reach, so a big level builds fast.

const CELL: float = 1.0
const SNOW_SHADER: Shader = preload("res://assets/shaders/snow.gdshader")
## How far beyond its radius a flat blends into the ground around it.
const FLAT_BLEND: float = 3.0
## Paths are trodden within this distance, fading out to PATH_OUTER.
const PATH_INNER: float = 0.8
const PATH_OUTER: float = 2.2
## How far past half its width a stream bed slopes up into the bank; the ice reaches as far.
const BANK: float = 2.0

var origin: Vector2 = Vector2.ZERO
var columns: int = 2
var rows: int = 2
var heights: PackedFloat32Array = PackedFloat32Array()
var trodden: PackedFloat32Array = PackedFloat32Array()
var streams: Array[StreamBed] = []


## One frozen stream or pond: its middle line, width, bed depth and ice height.
class StreamBed:
	extends RefCounted
	var points: PackedVector3Array = PackedVector3Array()
	var width: float = 0.0
	var depth: float = 0.0
	var ice: float = -0.45


static func from_layout(data: Dictionary) -> Terrain:
	var terrain: Terrain = Terrain.new()
	var corner: Vector3 = LevelData.vec3(data, "origin", Vector3(-50, 0, -50))
	var size: Vector3 = LevelData.vec3(data, "size", Vector3(100, 0, 100))
	terrain.origin = Vector2(corner.x, corner.z)
	terrain.columns = int(size.x / CELL) + 1
	terrain.rows = int(size.z / CELL) + 1
	terrain.heights.resize(terrain.columns * terrain.rows)
	terrain.trodden.resize(terrain.columns * terrain.rows)
	for raw: Dictionary in LevelData.list(data, "streams"):
		var bed: StreamBed = StreamBed.new()
		bed.points = LevelData.points(raw, "points")
		bed.width = LevelData.num(raw, "width", 4.0)
		bed.depth = LevelData.num(raw, "depth", 0.8)
		bed.ice = LevelData.num(raw, "ice", -0.45)
		if bed.points.size() > 1:
			terrain.streams.append(bed)
	terrain._base(data)
	for hill: Dictionary in LevelData.list(data, "hills"):
		terrain._hill(hill)
	for drift: Dictionary in LevelData.list(data, "drifts"):
		terrain._drift(drift)
	for flat: Dictionary in LevelData.list(data, "flats"):
		terrain._flat(flat)
	for bed: StreamBed in terrain.streams:
		terrain._carve(bed)
	var raw_paths: Variant = data.get("paths", [])
	if raw_paths is Array:
		var path_list: Array = raw_paths
		for raw: Variant in path_list:
			terrain._path(LevelData.points({"p": raw}, "p"))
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


## Where something standing at (x, z) rests: the snow, or the ice over a stream bed.
func surface_at(x: float, z: float) -> float:
	var height: float = height_at(x, z)
	for bed: StreamBed in streams:
		var distance: float = _polyline_distance(bed.points, Vector2(x, z))
		if height < bed.ice and distance < bed.width * 0.5 + BANK:
			height = bed.ice
	return height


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


## Snow noise everywhere and the hills that rise at the border.
func _base(data: Dictionary) -> void:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = int(LevelData.num(data, "seed", 1.0))
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	var edge: float = LevelData.num(data, "edge", 6.0)
	var edge_width: float = LevelData.num(data, "edge_width", 14.0)
	for row: int in rows:
		for column: int in columns:
			var point: Vector2 = _point(column, row)
			var height: float = noise.get_noise_2dv(point) * 0.6
			var border: float = minf(
				minf(column * CELL, (columns - 1 - column) * CELL),
				minf(row * CELL, (rows - 1 - row) * CELL)
			)
			var rise: float = 1.0 - clampf(border / edge_width, 0.0, 1.0)
			height += edge * rise * rise * (0.8 + 0.4 * noise.get_noise_2dv(point * 3.1))
			heights[row * columns + column] = height


## A round rise with a smooth (cosine) shoulder: a hill top at the given height above the
## ground around it.
func _hill(hill: Dictionary) -> void:
	var at: Vector3 = LevelData.vec3(hill, "at")
	var radius: float = LevelData.num(hill, "radius", 10.0)
	var height: float = LevelData.num(hill, "height", 2.0)
	var centre: Vector2 = Vector2(at.x, at.z)
	for index: int in _cells_near(centre, centre, radius):
		var distance: float = _point_of(index).distance_to(centre)
		if distance < radius:
			heights[index] += height * (0.5 + 0.5 * cos(PI * distance / radius))


## Snow blown against a wall or fence: a long ridge from one point to another, highest on
## its line and falling off over its width.
func _drift(drift: Dictionary) -> void:
	var a3: Vector3 = LevelData.vec3(drift, "from")
	var b3: Vector3 = LevelData.vec3(drift, "to")
	var a: Vector2 = Vector2(a3.x, a3.z)
	var b: Vector2 = Vector2(b3.x, b3.z)
	var width: float = LevelData.num(drift, "width", 2.0)
	var height: float = LevelData.num(drift, "height", 0.6)
	for index: int in _cells_near(a, b, width):
		var point: Vector2 = _point_of(index)
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, a, b)
		var across: float = closest.distance_to(point) / width
		if across >= 1.0:
			continue
		var along: float = (closest - a).length() / maxf(0.001, (b - a).length())
		var ends: float = smoothstep(0.0, 0.2, along) * (1.0 - smoothstep(0.8, 1.0, along))
		heights[index] += height * (1.0 - across * across) * ends


func _flat(flat: Dictionary) -> void:
	var at: Vector3 = LevelData.vec3(flat, "at")
	var radius: float = LevelData.num(flat, "radius", 5.0)
	var level: float = LevelData.num(flat, "height", 0.0)
	var centre: Vector2 = Vector2(at.x, at.z)
	for index: int in _cells_near(centre, centre, radius + FLAT_BLEND):
		var distance: float = _point_of(index).distance_to(centre)
		var share: float = 1.0 - smoothstep(radius, radius + FLAT_BLEND, distance)
		heights[index] = lerpf(heights[index], level, share)


## Lowers the ground into the bed once per cell, however many segments reach it.
func _carve(bed: StreamBed) -> void:
	var reach: float = bed.width * 0.5 + BANK
	var done: Dictionary[int, bool] = {}
	for segment: int in bed.points.size() - 1:
		var a: Vector2 = Vector2(bed.points[segment].x, bed.points[segment].z)
		var b: Vector2 = Vector2(bed.points[segment + 1].x, bed.points[segment + 1].z)
		for index: int in _cells_near(a, b, reach):
			if done.has(index):
				continue
			done[index] = true
			var distance: float = _polyline_distance(bed.points, _point_of(index))
			var carve: float = 1.0 - smoothstep(bed.width * 0.5, reach, distance)
			heights[index] = lerpf(heights[index], -bed.depth, carve)


func _path(path: PackedVector3Array) -> void:
	for segment: int in path.size() - 1:
		var a: Vector2 = Vector2(path[segment].x, path[segment].z)
		var b: Vector2 = Vector2(path[segment + 1].x, path[segment + 1].z)
		for index: int in _cells_near(a, b, PATH_OUTER):
			var point: Vector2 = _point_of(index)
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, a, b)
			var share: float = 1.0 - smoothstep(PATH_INNER, PATH_OUTER, closest.distance_to(point))
			trodden[index] = maxf(trodden[index], share)


## Indices of the grid cells inside the box around a segment, grown by a reach.
func _cells_near(a: Vector2, b: Vector2, reach: float) -> PackedInt32Array:
	var low: Vector2 = Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * reach - origin
	var high: Vector2 = Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * reach - origin
	var first_column: int = clampi(floori(low.x / CELL), 0, columns - 1)
	var last_column: int = clampi(ceili(high.x / CELL), 0, columns - 1)
	var first_row: int = clampi(floori(low.y / CELL), 0, rows - 1)
	var last_row: int = clampi(ceili(high.y / CELL), 0, rows - 1)
	var result: PackedInt32Array = PackedInt32Array()
	for row: int in range(first_row, last_row + 1):
		for column: int in range(first_column, last_column + 1):
			result.append(row * columns + column)
	return result


func _point(column: int, row: int) -> Vector2:
	return origin + Vector2(column, row) * CELL


func _point_of(index: int) -> Vector2:
	var column: int = index % columns
	return _point(column, floori(float(index - column) / float(columns) + 0.5))


static func _polyline_distance(line: PackedVector3Array, point: Vector2) -> float:
	var best: float = INF
	for index: int in line.size() - 1:
		var a: Vector2 = Vector2(line[index].x, line[index].z)
		var b: Vector2 = Vector2(line[index + 1].x, line[index + 1].z)
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, a, b)
		best = minf(best, closest.distance_to(point))
	return best
