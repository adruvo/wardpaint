class_name LogHouseBuilder
extends RefCounted
## Builds a log house from its layout entry: interlocking round logs with corner overhangs,
## door and window openings, a gable roof with snow, gables of boards, and its own ornament
## layout on every wall (OrnamentLayout). Collision is a few boxes per wall.
##
## Entry fields: id, at [x, z], yaw (degrees), size [width, depth], rows (logs per wall),
## density (0 sparse, 1 medium, 2 full), seed, lit (warm windows), floor (true for houses
## the player enters), door {wall, offset, width}, windows [{wall, offset}].
## Walls: 0 south (+z), 1 east (+x), 2 north (-z), 3 west (-x).

const LOG_RADIUS: float = 0.15
const LOG_STEP: float = 0.26
const OVERHANG: float = 0.24
const ROOF_PITCH: float = 38.0
const ROOF_OVERHANG: float = 0.55
const DOOR_HEIGHT: float = 2.05
const WINDOW_SIZE: Vector2 = Vector2(0.7, 0.62)
const WINDOW_SILL: float = 1.0
const WALL_SHADER: Shader = preload("res://assets/shaders/log_wall.gdshader")
const WOOD_SHADER: Shader = preload("res://assets/shaders/wood.gdshader")
const WINDOW_SHADER: Shader = preload("res://assets/shaders/window_pane.gdshader")
## How far the glass sits back from the outer face of the logs.
const PANE_SET_BACK: float = 0.14

var cells: Dictionary[StringName, int] = {}


func _init() -> void:
	cells = OrnamentLibrary.cells()


## The house node, its static body and openings; ground_y is the terrain height at its foot.
func build(entry: Dictionary, ground_y: float) -> Node3D:
	var house: Node3D = Node3D.new()
	house.name = LevelData.text(entry, "id", "house")
	var at: Vector3 = LevelData.vec3(entry, "at")
	house.position = Vector3(at.x, ground_y, at.z)
	house.rotation.y = deg_to_rad(LevelData.num(entry, "yaw", 0.0))
	var size: Vector3 = LevelData.vec3(entry, "size", Vector3(6.0, 0.0, 5.0))
	var width: float = size.x
	var depth: float = size.z
	var rows: int = int(LevelData.num(entry, "rows", 10.0))
	var height: float = rows * LOG_STEP + LOG_RADIUS
	var seed_value: int = int(LevelData.num(entry, "seed", 1.0))
	var density: OrnamentLayout.Density = (
		int(LevelData.num(entry, "density", 1.0)) as OrnamentLayout.Density
	)
	var openings: Array[Array] = _openings(entry, width, depth)
	var style: OrnamentStyle = OrnamentStyle.pick(seed_value)
	var front: int = int(LevelData.num(LevelData.dict(entry, "door"), "wall", -1.0))
	var walls_layout: Array = []
	var st: SurfaceTool = MeshKit.begin()
	for wall: int in 4:
		var length: float = width if wall % 2 == 0 else depth
		_logs(st, wall, width, depth, rows, openings[wall])
		var rects: Array[Rect2] = []
		rects.assign(openings[wall])
		# The door wall faces the path and its lanterns: it is the painter's showpiece.
		var painted: OrnamentLayout.Density = density
		if wall == front:
			painted = mini(density + 1, OrnamentLayout.Density.FULL) as OrnamentLayout.Density
		walls_layout.append(
			OrnamentLayout.wall(length, height, rects, painted, seed_value * 7 + wall, style)
		)
	var rise: float = depth * 0.5 * tan(deg_to_rad(ROOF_PITCH))
	_gables(st, width, depth, height, rise)
	for salt: int in [2, 1]:
		walls_layout.append(
			OrnamentLayout.gable(depth, rise, density, seed_value * 2 + salt, style)
		)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = WALL_SHADER
	material.set_shader_parameter(&"placements", OrnamentTexture.build(walls_layout, cells))
	material.set_shader_parameter(&"max_placements", OrnamentLayout.MAX_PLACEMENTS)
	material.set_shader_parameter(&"house_seed", float(seed_value % 31))
	material.set_shader_parameter(&"weathering", LevelData.num(entry, "weathering", 0.35))
	var walls: MeshInstance3D = MeshInstance3D.new()
	walls.name = "Walls"
	walls.mesh = MeshKit.finish(st, material)
	# Both faces cast shadows, so moonlight does not leak through the seams between logs.
	walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	house.add_child(walls)
	house.add_child(_roof(width, depth, height, rise))
	house.add_child(_body(entry, width, depth, height, rise, openings))
	_windows(house, entry, width, depth)
	return house


## Opening rects per wall in wall metres, from the door and window entries.
func _openings(entry: Dictionary, width: float, depth: float) -> Array[Array]:
	var result: Array[Array] = [[], [], [], []]
	if entry.has("door"):
		var door: Dictionary = LevelData.dict(entry, "door")
		var wall: int = int(LevelData.num(door, "wall", 0.0))
		var door_width: float = LevelData.num(door, "width", 1.1)
		var length: float = width if wall % 2 == 0 else depth
		var center: float = length * 0.5 + LevelData.num(door, "offset", 0.0)
		result[wall].append(Rect2(center - door_width * 0.5, 0.0, door_width, DOOR_HEIGHT))
	for window: Dictionary in LevelData.list(entry, "windows"):
		var wall: int = int(LevelData.num(window, "wall", 0.0))
		var length: float = width if wall % 2 == 0 else depth
		var center: float = length * 0.5 + LevelData.num(window, "offset", 0.0)
		result[wall].append(
			Rect2(center - WINDOW_SIZE.x * 0.5, WINDOW_SILL, WINDOW_SIZE.x, WINDOW_SIZE.y)
		)
	return result


## Start corner, direction and outward normal of a wall, in house space.
static func wall_frame(wall: int, width: float, depth: float) -> Array[Vector3]:
	match wall:
		0:
			return [Vector3(-width * 0.5, 0, depth * 0.5), Vector3.RIGHT, Vector3.BACK]
		1:
			return [Vector3(width * 0.5, 0, depth * 0.5), Vector3.FORWARD, Vector3.RIGHT]
		2:
			return [Vector3(width * 0.5, 0, -depth * 0.5), Vector3.LEFT, Vector3.FORWARD]
	return [Vector3(-width * 0.5, 0, -depth * 0.5), Vector3.BACK, Vector3.LEFT]


func _logs(
	st: SurfaceTool, wall: int, width: float, depth: float, rows: int, openings: Array
) -> void:
	var frame: Array[Vector3] = wall_frame(wall, width, depth)
	var length: float = width if wall % 2 == 0 else depth
	var shift: float = 0.0 if wall % 2 == 0 else LOG_STEP * 0.5
	for row: int in rows:
		var y: float = row * LOG_STEP + LOG_RADIUS + shift
		var pieces: Array[Vector2] = [Vector2(-OVERHANG, length + OVERHANG)]
		for item: Variant in openings:
			var opening: Rect2 = item
			if y + LOG_RADIUS * 0.6 < opening.position.y or y - LOG_RADIUS * 0.6 > opening.end.y:
				continue
			pieces = _cut(pieces, opening.position.x, opening.end.x)
		# Never thinner than half a step: neighbouring rows always overlap, no light seams.
		var radius: float = LOG_RADIUS * (1.0 + 0.06 * sin(float(row * 7 + wall * 3)))
		for piece: Vector2 in pieces:
			if piece.y - piece.x < 0.05:
				continue
			var a: Vector3 = frame[0] + frame[1] * piece.x + Vector3.UP * y
			var b: Vector3 = frame[0] + frame[1] * piece.y + Vector3.UP * y
			MeshKit.log_piece(st, a, b, radius, piece.x, 0.0, wall, frame[2])


static func _cut(pieces: Array[Vector2], start: float, end: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for piece: Vector2 in pieces:
		if end <= piece.x or start >= piece.y:
			result.append(piece)
			continue
		if start > piece.x:
			result.append(Vector2(piece.x, start))
		if end < piece.y:
			result.append(Vector2(end, piece.y))
	return result


## Board gables on the east and west walls (rows 4 and 5 of the ornament texture).
func _gables(st: SurfaceTool, width: float, depth: float, height: float, rise: float) -> void:
	for side: int in [1, 3]:
		var frame: Array[Vector3] = wall_frame(side, width, depth)
		var origin: Vector3 = frame[0] + Vector3.UP * height + frame[2] * 0.02
		var a: Vector3 = origin
		var b: Vector3 = origin + frame[1] * depth
		var top: Vector3 = origin + frame[1] * depth * 0.5 + Vector3.UP * rise
		var row: int = 4 if side == 1 else 5
		var outer: Array[Vector3] = [a, top, b]
		var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(depth * 0.5, rise), Vector2(depth, 0)]
		MeshKit.triangle(st, outer, uvs, row, 1.0)
		var inner: Array[Vector3] = [
			a - frame[2] * 0.06, b - frame[2] * 0.06, top - frame[2] * 0.06
		]
		MeshKit.triangle(st, inner, [uvs[0], uvs[2], uvs[1]], row, 0.0)


func _roof(width: float, depth: float, height: float, rise: float) -> MeshInstance3D:
	var st: SurfaceTool = MeshKit.begin()
	var slope: float = sqrt(pow(depth * 0.5, 2.0) + rise * rise) + ROOF_OVERHANG
	var angle: float = deg_to_rad(ROOF_PITCH)
	for side: float in [-1.0, 1.0]:
		var basis: Basis = Basis(Vector3.RIGHT, side * angle)
		var center: Vector3 = Vector3(
			0.0,
			height + rise * 0.5 + 0.12 - ROOF_OVERHANG * 0.5 * sin(angle),
			side * (depth * 0.25 + ROOF_OVERHANG * 0.5 * cos(angle))
		)
		MeshKit.box(
			st, Transform3D(basis, center), Vector3(width + ROOF_OVERHANG * 2.0, 0.16, slope)
		)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = WOOD_SHADER
	material.set_shader_parameter(&"snow_on_top", 1.0)
	material.set_shader_parameter(&"color_dark", Color("17110d"))
	material.set_shader_parameter(&"color_light", Color("2c2119"))
	var roof: MeshInstance3D = MeshInstance3D.new()
	roof.name = "Roof"
	roof.mesh = MeshKit.finish(st, material)
	roof.add_child(_roof_snow(width, depth, height, rise))
	return roof


## The soft edge of the snow on a roof: a rounded cornice that sags over both eaves, a
## mound along the ridge and a few icicles under the eaves, so the snow has thickness.
func _roof_snow(width: float, depth: float, height: float, rise: float) -> MeshInstance3D:
	var snow: SurfaceTool = MeshKit.begin()
	var ice: SurfaceTool = MeshKit.begin()
	var angle: float = deg_to_rad(ROOF_PITCH)
	var reach: float = depth * 0.5 + ROOF_OVERHANG * cos(angle)
	var eave_y: float = height + 0.2 - ROOF_OVERHANG * sin(angle) + 0.02
	var half: float = width * 0.5 + ROOF_OVERHANG - 0.08
	var pieces: int = maxi(3, ceili(half * 2.0 / 1.1))
	for side: float in [-1.0, 1.0]:
		for index: int in pieces:
			var x0: float = -half + half * 2.0 * index / pieces
			var x1: float = -half + half * 2.0 * (index + 1) / pieces
			var sag: float = 0.025 * sin(x0 * 2.3 + side + width)
			var radius: float = 0.085 + 0.025 * sin(x0 * 1.7 + depth + side)
			MeshKit.log_piece(
				snow,
				Vector3(x0 - 0.05, eave_y + sag, side * (reach - 0.02)),
				Vector3(x1 + 0.05, eave_y - sag, side * (reach - 0.02)),
				radius,
				0.0,
				0.0,
				0,
				Vector3.UP
			)
		for index: int in int(half * 2.2):
			var x: float = -half + 0.3 + index * 0.9 + 0.25 * sin(index * 2.7 + side * 1.3)
			if x > half - 0.2:
				break
			var length: float = 0.12 + 0.16 * absf(sin(index * 1.9 + width + side))
			PropParts.lathe(
				ice,
				Vector3(x, eave_y - 0.06, side * (reach - 0.03)),
				[Vector2(0.0, -length), Vector2(0.025, 0.0)] as Array[Vector2],
				5
			)
	MeshKit.log_piece(
		snow,
		Vector3(-half, height + rise + 0.23, 0.0),
		Vector3(half, height + rise + 0.23, 0.0),
		0.12,
		0.0,
		0.0,
		0,
		Vector3.UP
	)
	var mantle: MeshInstance3D = MeshInstance3D.new()
	mantle.name = "RoofSnow"
	mantle.mesh = MeshKit.finish(snow, Materials.plain(&"fir_snow"))
	var icicles: ArrayMesh = MeshKit.finish(ice, Materials.plain(&"ice"))
	if icicles.get_surface_count() > 0:
		var hanging: MeshInstance3D = MeshInstance3D.new()
		hanging.name = "Icicles"
		hanging.mesh = icicles
		hanging.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mantle.add_child(hanging)
	return mantle


func _body(
	entry: Dictionary,
	width: float,
	depth: float,
	height: float,
	rise: float,
	openings: Array[Array]
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	body.set_meta(&"matter", Matter.Kind.WOOD)
	for wall: int in 4:
		var frame: Array[Vector3] = wall_frame(wall, width, depth)
		var length: float = width if wall % 2 == 0 else depth
		for block: Rect2 in WallBlocks.solid(length, height, openings[wall]):
			var center: Vector3 = (
				frame[0]
				+ frame[1] * block.get_center().x
				+ Vector3.UP * block.get_center().y
				- frame[2] * 0.0
			)
			var shape: BoxShape3D = BoxShape3D.new()
			var along: Vector3 = frame[1].abs() * block.size.x
			shape.size = along + Vector3.UP * block.size.y + frame[2].abs() * LOG_RADIUS * 2.0
			_add_shape(body, shape, Transform3D(Basis.IDENTITY, center))
	var roof_angle: float = deg_to_rad(ROOF_PITCH)
	var slope: float = sqrt(pow(depth * 0.5, 2.0) + rise * rise)
	for side: float in [-1.0, 1.0]:
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = Vector3(width + ROOF_OVERHANG * 2.0, 0.2, slope + ROOF_OVERHANG)
		var center: Vector3 = Vector3(0.0, height + rise * 0.5, side * depth * 0.25)
		_add_shape(body, shape, Transform3D(Basis(Vector3.RIGHT, side * roof_angle), center))
	for side: float in [-1.0, 1.0]:
		var gable: BoxShape3D = BoxShape3D.new()
		gable.size = Vector3(0.2, rise, depth * 0.5)
		_add_shape(
			body,
			gable,
			Transform3D(Basis.IDENTITY, Vector3(side * width * 0.5, height + rise * 0.4, 0.0))
		)
	if LevelData.flag(entry, "floor", false):
		var floor_shape: BoxShape3D = BoxShape3D.new()
		floor_shape.size = Vector3(width - 0.2, 0.1, depth - 0.2)
		_add_shape(body, floor_shape, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)))
	return body


static func _add_shape(body: StaticBody3D, shape: Shape3D, xform: Transform3D) -> void:
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.transform = xform
	body.add_child(collision)


## Windows with depth: the pane sits back in the log wall behind reveal boards, a cross of
## mullions splits it into four, a sill and lintel frame it outside. The glass (window_pane
## shader) shows the warm room with its lamp and curtains when someone lives there.
func _windows(house: Node3D, entry: Dictionary, width: float, depth: float) -> void:
	var pane: ShaderMaterial = ShaderMaterial.new()
	pane.shader = WINDOW_SHADER
	pane.set_shader_parameter(&"lit", 1.0 if LevelData.flag(entry, "lit", false) else 0.0)
	pane.set_shader_parameter(&"seed", LevelData.num(entry, "seed", 0.0))
	pane.set_shader_parameter(&"pane_size", WINDOW_SIZE)
	var st: SurfaceTool = MeshKit.begin()
	var trim: SurfaceTool = MeshKit.begin()
	for window: Dictionary in LevelData.list(entry, "windows"):
		var wall: int = int(LevelData.num(window, "wall", 0.0))
		var frame: Array[Vector3] = wall_frame(wall, width, depth)
		var length: float = width if wall % 2 == 0 else depth
		var u: float = length * 0.5 + LevelData.num(window, "offset", 0.0)
		var center: Vector3 = (
			frame[0] + frame[1] * u + Vector3.UP * (WINDOW_SILL + WINDOW_SIZE.y * 0.5)
		)
		var basis: Basis = Basis(frame[1], Vector3.UP, frame[2])
		var glass: Vector3 = center - frame[2] * PANE_SET_BACK
		MeshKit.box(st, Transform3D(basis, glass), Vector3(WINDOW_SIZE.x, WINDOW_SIZE.y, 0.02))
		_window_frame(trim, basis, center, frame)
	var panes: MeshInstance3D = MeshInstance3D.new()
	panes.mesh = MeshKit.finish(st, pane)
	house.add_child(panes)
	var wood: ShaderMaterial = ShaderMaterial.new()
	wood.shader = WOOD_SHADER
	wood.set_shader_parameter(&"snow_on_top", 0.8)
	var trims: MeshInstance3D = MeshInstance3D.new()
	trims.mesh = MeshKit.finish(trim, wood)
	house.add_child(trims)


## Sill, lintel and posts outside; reveal boards from the wall face back to the glass; the
## mullion cross just in front of the glass.
static func _window_frame(
	trim: SurfaceTool, basis: Basis, center: Vector3, frame: Array[Vector3]
) -> void:
	var out: Vector3 = frame[2]
	var size: Vector2 = WINDOW_SIZE
	var sill: Vector3 = center - Vector3.UP * (size.y * 0.5 + 0.04) + out * 0.12
	MeshKit.box(trim, Transform3D(basis, sill), Vector3(size.x + 0.3, 0.07, 0.26))
	var lintel: Vector3 = center + Vector3.UP * (size.y * 0.5 + 0.05) + out * 0.1
	MeshKit.box(trim, Transform3D(basis, lintel), Vector3(size.x + 0.36, 0.1, 0.2))
	var deep: float = PANE_SET_BACK + 0.08
	for side: float in [-1.0, 1.0]:
		var post: Vector3 = center + frame[1] * side * (size.x * 0.5 + 0.05) + out * 0.1
		MeshKit.box(trim, Transform3D(basis, post), Vector3(0.09, size.y + 0.1, 0.2))
		var jamb: Vector3 = center + frame[1] * side * (size.x * 0.5 - 0.02) - out * 0.04
		MeshKit.box(trim, Transform3D(basis, jamb), Vector3(0.04, size.y, deep))
		var reveal: Vector3 = center + Vector3.UP * side * (size.y * 0.5 - 0.02) - out * 0.04
		MeshKit.box(trim, Transform3D(basis, reveal), Vector3(size.x, 0.04, deep))
	var mullion: Vector3 = center - out * (PANE_SET_BACK - 0.025)
	MeshKit.box(trim, Transform3D(basis, mullion), Vector3(0.045, size.y, 0.035))
	var transom: Vector3 = mullion + Vector3.UP * 0.02
	MeshKit.box(trim, Transform3D(basis, transom), Vector3(size.x, 0.045, 0.035))
