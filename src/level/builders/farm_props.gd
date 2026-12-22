class_name FarmProps
extends RefCounted
## Farm and field things of a level, built into PropParts: haystack (a stack around a pole
## with a snow cap), bare orchard tree, sledge with a load of logs, water trough, the mill
## wheel that still turns and its millstones, and the straw effigy on a pole that looks
## like a bubák from afar.


## Builds the kind into the parts; false when the kind is not one of these.
static func add(kind: String, entry: Dictionary, parts: PropParts) -> bool:
	var seed_value: int = int(LevelData.num(entry, "seed", 1.0))
	match kind:
		"haystack":
			_haystack(parts, seed_value)
		"tree":
			_tree(parts, seed_value, LevelData.num(entry, "height", 4.5))
		"sledge":
			_sledge(parts)
		"trough":
			_trough(parts)
		"mill_wheel":
			_mill_wheel(parts, LevelData.num(entry, "radius", 2.2))
		"effigy":
			_effigy(parts)
		"millstone":
			_millstone(parts)
		_:
			return false
	return true


static func _haystack(parts: PropParts, seed_value: int) -> void:
	var lean: float = 0.03 * sin(seed_value * 1.7)
	var profile: Array[Vector2] = [
		Vector2(1.05, 0.0),
		Vector2(1.45, 0.45),
		Vector2(1.55, 1.1),
		Vector2(1.35, 1.9),
		Vector2(0.95, 2.6),
		Vector2(0.5, 3.1),
		Vector2(0.12, 3.35),
		Vector2(0.0, 3.4),
	]
	PropParts.lathe(parts.tool(&"straw"), Vector3.ZERO, profile, 16, 0.07)
	var cap: Array[Vector2] = [
		Vector2(1.0, 2.55), Vector2(0.78, 2.85), Vector2(0.42, 3.2), Vector2(0.0, 3.47)
	]
	PropParts.lathe(parts.tool(&"fir_snow"), Vector3(lean, 0.02, 0.0), cap, 16, 0.12)
	MeshKit.log_piece(
		parts.tool(&"wood"),
		Vector3(0, 3.0, 0),
		Vector3(lean * 8.0, 4.1, 0),
		0.05,
		0.0,
		0.0,
		0,
		Vector3.UP
	)
	for index: int in 3:
		var angle: float = TAU * index / 3.0 + seed_value
		var foot: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * 1.9
		MeshKit.log_piece(
			parts.tool(&"wood"),
			foot,
			foot * 0.45 + Vector3.UP * 1.9,
			0.045,
			0.0,
			0.0,
			0,
			Vector3.UP
		)
	parts.size = Vector3(2.6, 2.6, 2.6)
	parts.matter = Matter.Kind.STRAW


## A bare fruit tree: a leaning trunk that forks three times, twig ends turned up, snow
## lying on the thicker limbs (the wood shader puts it on top).
static func _tree(parts: PropParts, seed_value: int, height: float) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var st: SurfaceTool = parts.tool(&"wood")
	var top: Vector3 = Vector3(
		rng.randf_range(-0.3, 0.3), height * 0.38, rng.randf_range(-0.3, 0.3)
	)
	MeshKit.log_piece(st, Vector3.DOWN * 0.2, top, 0.16, 0.0, 0.0, 0, Vector3.UP)
	_branch(st, rng, top, (top + Vector3.UP).normalized(), height * 0.34, 0.12, 3)
	parts.size = Vector3(0.4, height * 0.4, 0.4)


static func _branch(
	st: SurfaceTool,
	rng: RandomNumberGenerator,
	from: Vector3,
	direction: Vector3,
	length: float,
	radius: float,
	depth: int
) -> void:
	var count: int = 2 if depth < 3 else 3
	for index: int in count:
		var spin: float = TAU * (index + rng.randf()) / count
		var tilt: float = rng.randf_range(0.35, 0.75)
		var side: Vector3 = direction.cross(
			Vector3.RIGHT if absf(direction.x) < 0.9 else Vector3.BACK
		)
		var turned: Vector3 = direction.rotated(side.normalized(), tilt).rotated(direction, spin)
		turned = (turned + Vector3.UP * 0.25).normalized()
		var reach: float = length * rng.randf_range(0.75, 1.0)
		var end: Vector3 = from + turned * reach
		MeshKit.log_piece(st, from, end, radius, 0.0, 0.0, 0, Vector3.UP)
		if depth > 1:
			_branch(st, rng, end, turned, length * 0.62, radius * 0.62, depth - 1)


static func _sledge(parts: PropParts) -> void:
	var st: SurfaceTool = parts.tool(&"wood_grey")
	for x: float in [-0.5, 0.5]:
		MeshKit.log_piece(
			st, Vector3(x, 0.06, -1.1), Vector3(x, 0.06, 0.9), 0.05, 0.0, 0.0, 0, Vector3.UP
		)
		MeshKit.log_piece(
			st, Vector3(x, 0.06, -1.1), Vector3(x, 0.4, -1.45), 0.05, 0.0, 0.0, 0, Vector3.UP
		)
		for z: float in [-0.8, 0.0, 0.7]:
			MeshKit.box(
				st, Transform3D(Basis.IDENTITY, Vector3(x, 0.22, z)), Vector3(0.07, 0.32, 0.07)
			)
	for index: int in 9:
		var z: float = -0.95 + index * 0.22
		MeshKit.box(st, Transform3D(Basis.IDENTITY, Vector3(0, 0.4, z)), Vector3(1.15, 0.05, 0.18))
	var logs: SurfaceTool = parts.tool(&"wood")
	for row: int in 2:
		for index: int in 4 - row:
			var x: float = (index - (3 - row) * 0.5) * 0.26
			var y: float = 0.56 + row * 0.22
			MeshKit.log_piece(
				logs, Vector3(x, y, -0.85), Vector3(x, y, 0.85), 0.12, 0.0, 0.0, 0, Vector3.UP
			)
	parts.size = Vector3(1.2, 1.0, 2.2)


static func _trough(parts: PropParts) -> void:
	var st: SurfaceTool = parts.tool(&"wood_grey")
	var basis: Basis = Basis.IDENTITY
	MeshKit.box(st, Transform3D(basis, Vector3(0, 0.12, 0)), Vector3(0.7, 0.08, 2.0))
	for x: float in [-0.33, 0.33]:
		MeshKit.box(st, Transform3D(basis, Vector3(x, 0.4, 0)), Vector3(0.07, 0.56, 2.0))
	for z: float in [-0.97, 0.97]:
		MeshKit.box(st, Transform3D(basis, Vector3(0, 0.4, z)), Vector3(0.66, 0.56, 0.07))
	MeshKit.box(
		parts.tool(&"ice"), Transform3D(basis, Vector3(0, 0.55, 0)), Vector3(0.6, 0.04, 1.88)
	)
	parts.size = Vector3(0.75, 0.68, 2.05)


## A mill wheel turning on its axle (local x): two rims, spokes and paddles with icicles.
## The turning part is a Spinner; the axle blocks and a collider for the whole wheel stay.
static func _mill_wheel(parts: PropParts, radius: float) -> void:
	var wheel: Spinner = Spinner.new()
	wheel.name = "Wheel"
	wheel.position = Vector3(0, radius + 0.1, 0)
	var turning: PropParts = PropParts.new()
	var st: SurfaceTool = turning.tool(&"wood_grey")
	var spokes: int = 12
	for side: float in [-0.42, 0.42]:
		for index: int in spokes:
			var a: float = TAU * index / spokes
			var b: float = TAU * (index + 1) / spokes
			var pa: Vector3 = Vector3(side, cos(a) * radius, sin(a) * radius)
			var pb: Vector3 = Vector3(side, cos(b) * radius, sin(b) * radius)
			MeshKit.log_piece(st, pa, pb, 0.07, 0.0, 0.0, 0, Vector3.UP)
			if index % 2 == 0:
				MeshKit.log_piece(
					st,
					Vector3(side, 0, 0),
					pa * Vector3(1, 0.97, 0.97),
					0.05,
					0.0,
					0.0,
					0,
					Vector3.UP
				)
	for index: int in spokes:
		var a: float = TAU * (index + 0.5) / spokes
		var out: Vector3 = Vector3(0, cos(a), sin(a))
		var tangent: Vector3 = Vector3(0, -sin(a), cos(a))
		var basis: Basis = Basis(Vector3.RIGHT, tangent, out)
		MeshKit.box(st, Transform3D(basis, out * (radius - 0.05)), Vector3(0.95, 0.06, 0.55))
		for drip: int in 3:
			var at: Vector3 = out * (radius + 0.2) + Vector3((drip - 1) * 0.3, 0, 0)
			PropParts.lathe(
				turning.tool(&"ice"),
				at,
				[Vector2(0.0, -0.18 - drip * 0.07), Vector2(0.04, 0.0)] as Array[Vector2],
				5
			)
	MeshKit.log_piece(st, Vector3(-0.8, 0, 0), Vector3(0.8, 0, 0), 0.14, 0.0, 0.0, 0, Vector3.UP)
	for mesh: MeshInstance3D in turning.meshes():
		wheel.add_child(mesh)
	parts.nodes.append(wheel)
	var frame: SurfaceTool = parts.tool(&"wood")
	for x: float in [-0.95, 0.95]:
		MeshKit.box(
			frame,
			Transform3D(Basis.IDENTITY, Vector3(x, (radius + 0.1) * 0.5, 0)),
			Vector3(0.25, radius + 0.3, 0.3)
		)
	parts.size = Vector3(1.0, radius * 2.0, radius * 2.0)


## A straw figure on a pole with rag strips: from afar it reads as a bubák, close up it is
## only straw (the village burns one at the end of winter).
static func _effigy(parts: PropParts) -> void:
	var pole: SurfaceTool = parts.tool(&"wood")
	MeshKit.log_piece(pole, Vector3(0, -0.3, 0), Vector3(0, 2.6, 0), 0.05, 0.0, 0.0, 0, Vector3.UP)
	MeshKit.log_piece(
		pole, Vector3(-0.75, 1.75, 0), Vector3(0.75, 1.8, 0), 0.04, 0.0, 0.0, 0, Vector3.RIGHT
	)
	var straw: SurfaceTool = parts.tool(&"straw")
	var dress: Array[Vector2] = [
		Vector2(0.55, 0.55),
		Vector2(0.42, 1.0),
		Vector2(0.3, 1.55),
		Vector2(0.22, 1.85),
		Vector2(0.0, 1.95)
	]
	PropParts.lathe(straw, Vector3.ZERO, dress, 10, 0.18)
	var head: Array[Vector2] = [
		Vector2(0.0, 1.98),
		Vector2(0.17, 2.08),
		Vector2(0.2, 2.25),
		Vector2(0.13, 2.42),
		Vector2(0.0, 2.5)
	]
	PropParts.lathe(straw, Vector3.ZERO, head, 8, 0.1)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(
			straw,
			Transform3D(Basis(Vector3.BACK, side * 0.25), Vector3(side * 0.6, 1.62, 0)),
			Vector3(0.12, 0.45, 0.12)
		)
	var cloth: SurfaceTool = parts.tool(&"cloth_red")
	for index: int in 5:
		var angle: float = TAU * index / 5.0
		var at: Vector3 = Vector3(cos(angle) * 0.3, 1.3, sin(angle) * 0.3)
		MeshKit.box(cloth, Transform3D(Basis(Vector3.UP, -angle), at), Vector3(0.02, 0.6, 0.09))
	MeshKit.box(
		parts.tool(&"limewash"),
		Transform3D(Basis.IDENTITY, Vector3(0, 1.88, 0.0)),
		Vector3(0.5, 0.06, 0.5)
	)
	parts.size = Vector3(0.5, 2.5, 0.5)
	parts.matter = Matter.Kind.STRAW


## The miller's stones on a timber stand, a hopper above them.
static func _millstone(parts: PropParts) -> void:
	var st: SurfaceTool = parts.tool(&"wood_plain")
	MeshKit.box(st, Transform3D(Basis.IDENTITY, Vector3(0, 0.35, 0)), Vector3(1.7, 0.7, 1.7))
	var stone: SurfaceTool = parts.tool(&"stone")
	for y: float in [0.7, 0.92]:
		PropParts.lathe(
			stone,
			Vector3(0, y, 0),
			(
				[Vector2(0.72, 0.0), Vector2(0.75, 0.04), Vector2(0.75, 0.18), Vector2(0.12, 0.2)]
				as Array[Vector2]
			),
			16
		)
	var hopper: Array[Vector2] = [Vector2(0.1, 1.35), Vector2(0.45, 1.75), Vector2(0.46, 1.8)]
	PropParts.lathe(parts.tool(&"wood_pale"), Vector3.ZERO, hopper, 4)
	for side: float in [-0.6, 0.6]:
		MeshKit.box(
			st, Transform3D(Basis.IDENTITY, Vector3(side, 1.3, 0)), Vector3(0.08, 1.2, 0.08)
		)
	parts.size = Vector3(1.7, 1.12, 1.7)
	parts.matter = Matter.Kind.STONE
