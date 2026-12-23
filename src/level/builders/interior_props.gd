class_name InteriorProps
extends RefCounted
## Things inside houses and sheds, built into PropParts: the painter's workbench with
## brushes and pots, shelves of jars, a table, a bed with a fleece, sacks, limewash
## buckets, crates, the white clay stove of a village room, tools hung on a wall, a ladder
## a heap of straw, and a plank floor (its collider comes from the house). Wood indoors
## has no snow ("wood_plain", "wood_pale").


## Builds the kind into the parts; false when the kind is not one of these.
static func add(kind: String, entry: Dictionary, parts: PropParts) -> bool:
	var seed_value: int = int(LevelData.num(entry, "seed", 1.0))
	# Seen only through doors and windows, from a few houses away at most.
	parts.reach = 35.0
	match kind:
		"workbench":
			_workbench(parts)
		"shelf":
			_shelf(parts, seed_value)
		"table":
			_table(parts)
		"bed":
			_bed(parts)
		"sack":
			_sack(parts, seed_value)
		"bucket":
			_bucket(parts, Vector3.ZERO)
			parts.size = Vector3(0.4, 0.4, 0.4)
		"crate":
			_crate(parts)
		"stove":
			_stove(parts)
		"tools":
			_tools(parts)
		"ladder":
			_ladder(parts, LevelData.num(entry, "height", 3.0))
		"straw_heap":
			_straw_heap(parts, seed_value)
		"planks":
			_planks(parts, LevelData.vec3(entry, "size", Vector3(4, 0, 4)))
		_:
			return false
	return true


static func _legs(st: SurfaceTool, half: Vector2, height: float) -> void:
	for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var at: Vector3 = Vector3(corner.x * half.x, height * 0.5, corner.y * half.y)
		MeshKit.box(st, Transform3D(Basis.IDENTITY, at), Vector3(0.08, height, 0.08))


## The painter's bench: a thick top, limewash spilt and dried on it, two buckets, a pot of
## brushes and a pattern board leaning on the wall behind.
static func _workbench(parts: PropParts) -> void:
	var st: SurfaceTool = parts.tool(&"wood_pale")
	MeshKit.box(st, Transform3D(Basis.IDENTITY, Vector3(0, 0.88, 0)), Vector3(2.0, 0.1, 0.7))
	_legs(st, Vector2(0.9, 0.28), 0.84)
	MeshKit.box(st, Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0)), Vector3(1.8, 0.05, 0.55))
	var lime: SurfaceTool = parts.tool(&"limewash")
	MeshKit.box(
		lime,
		Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.3, 0.935, 0.05)),
		Vector3(0.5, 0.01, 0.3)
	)
	MeshKit.box(
		lime,
		Transform3D(Basis(Vector3.UP, -0.2), Vector3(-0.5, 0.935, -0.1)),
		Vector3(0.25, 0.01, 0.4)
	)
	_bucket(parts, Vector3(0.65, 0.93, 0.08))
	_bucket(parts, Vector3(-0.75, 0.0, 0.55))
	PropParts.lathe(
		parts.tool(&"stone"),
		Vector3(-0.2, 0.93, 0.12),
		[Vector2(0.07, 0.0), Vector2(0.09, 0.08), Vector2(0.075, 0.16)] as Array[Vector2],
		8
	)
	var handles: SurfaceTool = parts.tool(&"wood_plain")
	for index: int in 4:
		var tip: Vector3 = Vector3(-0.2 + (index - 1.5) * 0.03, 1.42, 0.12 + (index % 2) * 0.03)
		MeshKit.log_piece(handles, Vector3(-0.2, 0.98, 0.12), tip, 0.012, 0.0, 0.0, 0, Vector3.UP)
		MeshKit.box(
			lime, Transform3D(Basis.IDENTITY, tip + Vector3.UP * 0.04), Vector3(0.035, 0.09, 0.035)
		)
	var board: Basis = Basis(Vector3.RIGHT, -0.18)
	MeshKit.box(st, Transform3D(board, Vector3(0.0, 1.35, -0.3)), Vector3(0.9, 0.8, 0.03))
	_star(lime, Transform3D(board, Vector3(0.0, 1.35, -0.28)), 0.3)
	parts.size = Vector3(2.0, 0.93, 0.7)


## An eight-point star of two squares, the painter's pattern board motif.
static func _star(st: SurfaceTool, frame: Transform3D, size: float) -> void:
	for turn: float in [0.0, PI * 0.25]:
		var basis: Basis = frame.basis * Basis(Vector3.BACK, turn)
		MeshKit.box(st, Transform3D(basis, frame.origin), Vector3(size, size, 0.01))


static func _shelf(parts: PropParts, seed_value: int) -> void:
	var st: SurfaceTool = parts.tool(&"wood_plain")
	for x: float in [-0.75, 0.75]:
		MeshKit.box(st, Transform3D(Basis.IDENTITY, Vector3(x, 0.9, 0)), Vector3(0.06, 1.8, 0.32))
	for y: float in [0.3, 0.85, 1.4]:
		MeshKit.box(st, Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), Vector3(1.5, 0.04, 0.32))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var kinds: Array[StringName] = [&"stone", &"honey", &"limewash", &"paper"]
	for y: float in [0.32, 0.87, 1.42]:
		var x: float = -0.62
		while x < 0.62:
			var radius: float = rng.randf_range(0.05, 0.09)
			var tall: float = rng.randf_range(0.12, 0.26)
			var profile: Array[Vector2] = [
				Vector2(radius, 0.0),
				Vector2(radius * 1.15, tall * 0.6),
				Vector2(radius * 0.6, tall),
				Vector2(0.0, tall)
			]
			PropParts.lathe(
				parts.tool(kinds[rng.randi() % kinds.size()]), Vector3(x + radius, y, 0), profile, 8
			)
			x += radius * 2.0 + rng.randf_range(0.03, 0.12)
	parts.size = Vector3(1.5, 1.8, 0.32)


static func _table(parts: PropParts) -> void:
	var st: SurfaceTool = parts.tool(&"wood_pale")
	MeshKit.box(st, Transform3D(Basis.IDENTITY, Vector3(0, 0.76, 0)), Vector3(1.4, 0.07, 0.85))
	_legs(st, Vector2(0.6, 0.35), 0.74)
	MeshKit.box(
		parts.tool(&"cloth_red"),
		Transform3D(Basis.IDENTITY, Vector3(0, 0.8, 0)),
		Vector3(0.5, 0.01, 0.9)
	)
	PropParts.lathe(
		parts.tool(&"stone"),
		Vector3(0.3, 0.8, 0.1),
		[Vector2(0.1, 0.0), Vector2(0.12, 0.05), Vector2(0.0, 0.055)] as Array[Vector2],
		10
	)
	parts.size = Vector3(1.4, 0.8, 0.85)


static func _bed(parts: PropParts) -> void:
	var st: SurfaceTool = parts.tool(&"wood_plain")
	MeshKit.box(st, Transform3D(Basis.IDENTITY, Vector3(0, 0.42, 0)), Vector3(0.95, 0.1, 2.0))
	_legs(st, Vector2(0.42, 0.92), 0.4)
	MeshKit.box(st, Transform3D(Basis.IDENTITY, Vector3(0, 0.7, -0.97)), Vector3(0.95, 0.6, 0.06))
	MeshKit.box(
		parts.tool(&"fleece"),
		Transform3D(Basis(Vector3.UP, 0.05), Vector3(0, 0.52, 0.15)),
		Vector3(0.9, 0.12, 1.5)
	)
	MeshKit.box(
		parts.tool(&"cloth_red"),
		Transform3D(Basis.IDENTITY, Vector3(0, 0.6, -0.7)),
		Vector3(0.7, 0.14, 0.35)
	)
	parts.size = Vector3(0.95, 0.6, 2.0)


static func _sack(parts: PropParts, seed_value: int) -> void:
	var lean: float = 0.04 * sin(seed_value * 2.3)
	var profile: Array[Vector2] = [
		Vector2(0.2, 0.0),
		Vector2(0.3, 0.15),
		Vector2(0.3, 0.45),
		Vector2(0.18, 0.65),
		Vector2(0.08, 0.72),
		Vector2(0.0, 0.74)
	]
	PropParts.lathe(parts.tool(&"paper"), Vector3(lean, 0, 0), profile, 10, 0.1)
	parts.size = Vector3(0.55, 0.7, 0.55)
	parts.matter = Matter.Kind.STRAW


## A wooden limewash bucket with iron hoops, full to the rim.
static func _bucket(parts: PropParts, at: Vector3) -> void:
	var wall: Array[Vector2] = [Vector2(0.15, 0.0), Vector2(0.19, 0.34)]
	PropParts.lathe(parts.tool(&"wood_plain"), at, wall, 12)
	for y: float in [0.06, 0.27]:
		var hoop: Array[Vector2] = [
			Vector2(0.158 + y * 0.12, y), Vector2(0.16 + y * 0.12, y + 0.03)
		]
		PropParts.lathe(parts.tool(&"iron"), at, hoop, 12)
	var top: Array[Vector2] = [Vector2(0.18, 0.3), Vector2(0.0, 0.305)]
	PropParts.lathe(parts.tool(&"limewash"), at, top, 12)


static func _crate(parts: PropParts) -> void:
	var st: SurfaceTool = parts.tool(&"wood_pale")
	for y: float in [0.1, 0.3, 0.5]:
		for side: int in 4:
			var basis: Basis = Basis(Vector3.UP, side * PI * 0.5)
			MeshKit.box(
				st, Transform3D(basis, basis * Vector3(0, y, 0.33)), Vector3(0.7, 0.17, 0.04)
			)
	MeshKit.box(st, Transform3D(Basis.IDENTITY, Vector3(0, 0.61, 0)), Vector3(0.7, 0.04, 0.7))
	parts.size = Vector3(0.7, 0.62, 0.7)


## The white clay stove of a village room with a bench along it and embers in its mouth;
## its corners carry painted teeth like the house corners.
static func _stove(parts: PropParts) -> void:
	var clay: SurfaceTool = parts.tool(&"limewash")
	MeshKit.box(clay, Transform3D(Basis.IDENTITY, Vector3(0, 0.55, 0)), Vector3(1.6, 1.1, 1.3))
	MeshKit.box(clay, Transform3D(Basis.IDENTITY, Vector3(0.2, 1.4, 0)), Vector3(1.0, 0.6, 1.0))
	MeshKit.box(clay, Transform3D(Basis.IDENTITY, Vector3(0.3, 2.2, 0)), Vector3(0.45, 1.1, 0.45))
	MeshKit.box(
		parts.tool(&"stone"),
		Transform3D(Basis.IDENTITY, Vector3(-0.81, 0.45, 0)),
		Vector3(0.02, 0.4, 0.55)
	)
	MeshKit.box(
		parts.tool(&"honey"),
		Transform3D(Basis.IDENTITY, Vector3(-0.79, 0.35, 0)),
		Vector3(0.03, 0.15, 0.45)
	)
	var red: SurfaceTool = parts.tool(&"cloth_red")
	for index: int in 6:
		var z: float = -0.55 + index * 0.22
		MeshKit.box(
			red,
			Transform3D(Basis(Vector3.RIGHT, PI * 0.25), Vector3(-0.805, 1.0, z)),
			Vector3(0.01, 0.09, 0.09)
		)
	var bench: SurfaceTool = parts.tool(&"wood_plain")
	MeshKit.box(bench, Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0.85)), Vector3(1.6, 0.07, 0.4))
	_legs(bench, Vector2(0.7, 0.15), 0.42)
	parts.size = Vector3(1.6, 1.7, 1.3)
	parts.matter = Matter.Kind.STONE


## A rake, a scythe, a flail and a coil of rope on pegs along a wall (local z is the wall).
static func _tools(parts: PropParts) -> void:
	var st: SurfaceTool = parts.tool(&"wood_plain")
	MeshKit.box(st, Transform3D(Basis.IDENTITY, Vector3(0, 1.9, 0.03)), Vector3(2.2, 0.08, 0.05))
	MeshKit.log_piece(
		st, Vector3(-0.8, 1.95, 0.08), Vector3(-0.85, 0.2, 0.1), 0.02, 0.0, 0.0, 0, Vector3.UP
	)
	MeshKit.box(st, Transform3D(Basis.IDENTITY, Vector3(-0.8, 1.95, 0.1)), Vector3(0.5, 0.05, 0.05))
	for index: int in 7:
		MeshKit.box(
			st,
			Transform3D(Basis.IDENTITY, Vector3(-1.02 + index * 0.07, 2.02, 0.1)),
			Vector3(0.015, 0.12, 0.015)
		)
	MeshKit.log_piece(
		st, Vector3(0.1, 2.0, 0.08), Vector3(-0.05, 0.25, 0.08), 0.02, 0.0, 0.0, 0, Vector3.UP
	)
	var iron: SurfaceTool = parts.tool(&"iron")
	for index: int in 6:
		var a: Vector3 = Vector3(0.1 + index * 0.12, 2.0 - index * index * 0.012, 0.09)
		var b: Vector3 = Vector3(0.22 + index * 0.12, 2.0 - (index + 1) * (index + 1) * 0.012, 0.09)
		MeshKit.log_piece(iron, a, b, 0.012, 0.0, 0.0, 0, Vector3.UP)
	MeshKit.log_piece(
		st, Vector3(0.75, 1.9, 0.08), Vector3(0.78, 0.9, 0.1), 0.025, 0.0, 0.0, 0, Vector3.UP
	)
	MeshKit.log_piece(
		st, Vector3(0.78, 0.9, 0.1), Vector3(0.74, 0.35, 0.14), 0.03, 0.0, 0.0, 0, Vector3.UP
	)
	PropParts.lathe(
		parts.tool(&"straw"),
		Vector3(0.4, 1.45, 0.12),
		[Vector2(0.16, 0.0), Vector2(0.18, 0.08), Vector2(0.16, 0.16)] as Array[Vector2],
		10
	)
	parts.size = Vector3.ZERO


static func _ladder(parts: PropParts, height: float) -> void:
	var st: SurfaceTool = parts.tool(&"wood_plain")
	for x: float in [-0.25, 0.25]:
		MeshKit.log_piece(
			st, Vector3(x, 0, 0), Vector3(x, height, 0), 0.035, 0.0, 0.0, 0, Vector3.UP
		)
	var rungs: int = int(height / 0.32)
	for index: int in rungs:
		var y: float = 0.25 + index * 0.32
		MeshKit.log_piece(
			st, Vector3(-0.27, y, 0), Vector3(0.27, y, 0), 0.022, 0.0, 0.0, 0, Vector3.RIGHT
		)
	parts.size = Vector3.ZERO


static func _straw_heap(parts: PropParts, seed_value: int) -> void:
	var profile: Array[Vector2] = [
		Vector2(1.0, 0.0),
		Vector2(0.85, 0.25),
		Vector2(0.55, 0.45),
		Vector2(0.2, 0.55),
		Vector2(0.0, 0.57)
	]
	PropParts.lathe(parts.tool(&"straw"), Vector3.ZERO, profile, 12, 0.15 + 0.03 * (seed_value % 3))
	parts.size = Vector3.ZERO
	parts.matter = Matter.Kind.STRAW


## Floor boards over an area (size [w, d], boards run along local z), a little uneven,
## with a skirting board along the walls that hides the gap under the bottom log.
static func _planks(parts: PropParts, size: Vector3) -> void:
	var st: SurfaceTool = parts.tool(&"wood_plain")
	var boards: int = maxi(1, int(size.x / 0.24))
	var board_width: float = size.x / boards
	for index: int in boards:
		var x: float = -size.x * 0.5 + (index + 0.5) * board_width
		var y: float = 0.07 + 0.006 * sin(index * 2.7)
		MeshKit.box(
			st,
			Transform3D(Basis.IDENTITY, Vector3(x, y, 0)),
			Vector3(board_width - 0.012, 0.04, size.z)
		)
	for side: float in [-1.0, 1.0]:
		var along_x: Vector3 = Vector3(0, 0.12, side * (size.z * 0.5 - 0.03))
		var along_z: Vector3 = Vector3(side * (size.x * 0.5 - 0.03), 0.12, 0)
		MeshKit.box(st, Transform3D(Basis.IDENTITY, along_x), Vector3(size.x, 0.2, 0.06))
		MeshKit.box(st, Transform3D(Basis.IDENTITY, along_z), Vector3(0.06, 0.2, size.z))
	parts.size = Vector3.ZERO
