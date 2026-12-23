class_name VillageProps
extends RefCounted
## Small things of a village, each from a layout entry {kind, at, yaw, y}. The yard kinds
## live here (woodpile, stump, well, crossroad cross, beehive, barrel, bench, bridge, shelter
## (a lean-to with a flat roof), threshold stone); FieldProps builds what stands in the open
## snow (haystack, logs, branches, signpost), FarmProps the farm kinds and InteriorProps the
## things inside houses.

var terrain: Terrain


func _init(level_terrain: Terrain) -> void:
	terrain = level_terrain


func build(entry: Dictionary) -> Node3D:
	var kind: String = LevelData.text(entry, "kind")
	var at: Vector3 = LevelData.vec3(entry, "at")
	var root: Node3D = Node3D.new()
	root.name = LevelData.text(entry, "id", kind)
	var base_y: float = terrain.height_at(at.x, at.z)
	if entry.has("y"):
		base_y = LevelData.num(entry, "y", 0.0)
	root.position = Vector3(at.x, base_y, at.z)
	root.rotation.y = deg_to_rad(LevelData.num(entry, "yaw", 0.0))
	var parts: PropParts = PropParts.new()
	var known: bool = (
		_yard(kind, entry, parts)
		or FieldProps.add(kind, entry, parts)
		or FarmProps.add(kind, entry, parts)
		or InteriorProps.add(kind, entry, parts)
	)
	if not known:
		push_error("Unknown prop kind %s" % kind)
	for mesh: MeshInstance3D in parts.meshes():
		root.add_child(mesh)
	for node: Node3D in parts.nodes:
		root.add_child(node)
	for body: StaticBody3D in parts.bodies:
		root.add_child(body)
	if parts.size == Vector3.ZERO:
		return root
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(&"matter", parts.matter)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = parts.size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3.UP * parts.size.y * 0.5
	body.add_child(collision)
	root.add_child(body)
	return root


## The things of a village yard; false when the kind is not one of them.
static func _yard(kind: String, entry: Dictionary, parts: PropParts) -> bool:
	var st: SurfaceTool = parts.tool(&"wood")
	match kind:
		"woodpile":
			for row: int in 4:
				for index: int in 7 - row:
					var x: float = (index - (6 - row) * 0.5) * 0.3
					var y: float = 0.15 + row * 0.27
					MeshKit.log_piece(
						st, Vector3(x, y, -0.6), Vector3(x, y, 0.6), 0.14, 0.0, 0.0, 0, Vector3.UP
					)
			parts.size = Vector3(2.1, 1.1, 1.2)
		"stump":
			MeshKit.log_piece(
				st, Vector3(0, 0, 0), Vector3(0, 0.55, 0), 0.38, 0.0, 0.0, 0, Vector3.UP
			)
			parts.size = Vector3(0.75, 0.55, 0.75)
		"well":
			for side: int in 4:
				var basis: Basis = Basis(Vector3.UP, side * PI * 0.5)
				for row: int in 3:
					MeshKit.box(
						st,
						Transform3D(basis, basis * Vector3(0, 0.15 + row * 0.28, 0.6)),
						Vector3(1.4, 0.26, 0.2)
					)
			for x: float in [-0.6, 0.6]:
				MeshKit.box(
					st, Transform3D(Basis.IDENTITY, Vector3(x, 1.3, 0)), Vector3(0.12, 1.8, 0.12)
				)
			for side: float in [-1.0, 1.0]:
				var roof: Basis = Basis(Vector3.RIGHT, side * 0.7)
				MeshKit.box(
					st, Transform3D(roof, Vector3(0, 2.3, side * 0.35)), Vector3(1.6, 0.06, 0.95)
				)
			parts.size = Vector3(1.4, 0.9, 1.4)
		"cross":
			var extra: SurfaceTool = parts.tool(&"limewash")
			MeshKit.box(
				st, Transform3D(Basis.IDENTITY, Vector3(0, 1.3, 0)), Vector3(0.16, 2.6, 0.16)
			)
			MeshKit.box(
				st, Transform3D(Basis.IDENTITY, Vector3(0, 1.95, 0)), Vector3(1.0, 0.14, 0.14)
			)
			for side: float in [-1.0, 1.0]:
				var roof: Basis = Basis(Vector3.BACK, side * 0.8)
				MeshKit.box(
					st, Transform3D(roof, Vector3(side * 0.18, 2.72, 0)), Vector3(0.5, 0.04, 0.34)
				)
			MeshKit.box(
				extra,
				Transform3D(Basis.IDENTITY, Vector3(0, 1.95, 0.08)),
				Vector3(0.84, 0.05, 0.02)
			)
			parts.size = Vector3(0.3, 2.6, 0.3)
		"beehive":
			var extra: SurfaceTool = parts.tool(&"limewash")
			MeshKit.log_piece(
				st, Vector3(0, 0.55, -0.1), Vector3(0, 1.15, -0.1), 0.3, 0.0, 0.0, 0, Vector3.UP
			)
			MeshKit.box(
				st, Transform3D(Basis.IDENTITY, Vector3(0, 0.27, -0.1)), Vector3(0.12, 0.55, 0.12)
			)
			MeshKit.box(
				extra,
				Transform3D(Basis.IDENTITY, Vector3(0, 0.85, 0.205)),
				Vector3(0.36, 0.36, 0.02)
			)
			parts.size = Vector3(0.6, 1.2, 0.6)
		"barrel":
			var extra: SurfaceTool = parts.tool(&"iron")
			MeshKit.log_piece(
				st, Vector3(0, 0, 0), Vector3(0, 0.9, 0), 0.32, 0.0, 0.0, 0, Vector3.UP
			)
			for y: float in [0.15, 0.75]:
				MeshKit.log_piece(
					extra,
					Vector3(0, y - 0.03, 0),
					Vector3(0, y + 0.03, 0),
					0.335,
					0.0,
					0.0,
					0,
					Vector3.UP
				)
			parts.size = Vector3(0.64, 0.9, 0.64)
		"bench":
			MeshKit.box(
				st, Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)), Vector3(1.8, 0.08, 0.36)
			)
			for x: float in [-0.7, 0.7]:
				MeshKit.box(
					st, Transform3D(Basis.IDENTITY, Vector3(x, 0.22, 0)), Vector3(0.08, 0.44, 0.3)
				)
			parts.size = Vector3(1.8, 0.5, 0.4)
		"bridge":
			var span: float = LevelData.num(entry, "length", 8.0)
			for index: int in int(span / 0.3):
				var z: float = -span * 0.5 + (index + 0.5) * 0.3
				MeshKit.box(
					st, Transform3D(Basis.IDENTITY, Vector3(0, 0.0, z)), Vector3(2.4, 0.1, 0.28)
				)
			for x: float in [-1.15, 1.15]:
				MeshKit.box(
					st, Transform3D(Basis.IDENTITY, Vector3(x, 0.85, 0)), Vector3(0.08, 0.08, span)
				)
				for z: float in [-span * 0.5, 0.0, span * 0.5]:
					MeshKit.box(
						st,
						Transform3D(Basis.IDENTITY, Vector3(x, 0.4, z)),
						Vector3(0.12, 0.9, 0.12)
					)
			parts.bodies.append(_rails(span))
			parts.size = Vector3(2.4, 0.1, span)
		"shelter":
			MeshKit.box(
				st, Transform3D(Basis.IDENTITY, Vector3(0, 2.0, 0)), Vector3(4.0, 0.14, 3.0)
			)
			for corner: Vector2 in [
				Vector2(-1.8, -1.3), Vector2(1.8, -1.3), Vector2(-1.8, 1.3), Vector2(1.8, 1.3)
			]:
				MeshKit.box(
					st,
					Transform3D(Basis.IDENTITY, Vector3(corner.x, 1.0, corner.y)),
					Vector3(0.14, 2.0, 0.14)
				)
			parts.bodies.append(_slab(Vector3(4.0, 0.14, 3.0), Vector3(0, 2.0, 0)))
			for corner: Vector2 in [
				Vector2(-1.8, -1.3), Vector2(1.8, -1.3), Vector2(-1.8, 1.3), Vector2(1.8, 1.3)
			]:
				parts.bodies.append(
					_slab(Vector3(0.16, 2.0, 0.16), Vector3(corner.x, 1.0, corner.y))
				)
			parts.size = Vector3.ZERO
		"threshold":
			var extra: SurfaceTool = parts.tool(&"stone")
			MeshKit.box(
				extra,
				Transform3D(Basis(Vector3.UP, 0.04), Vector3(0, 0.06, 0)),
				Vector3(1.5, 0.12, 0.7)
			)
			parts.size = Vector3(1.5, 0.12, 0.7)
			parts.matter = Matter.Kind.STONE
		_:
			return false
	return true


## The two hand rails of a bridge as colliders, so nobody falls off by accident.
static func _rails(span: float) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(&"matter", Matter.Kind.WOOD)
	for x: float in [-1.15, 1.15]:
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = Vector3(0.12, 0.9, span)
		var collision: CollisionShape3D = CollisionShape3D.new()
		collision.shape = shape
		collision.position = Vector3(x, 0.45, 0)
		body.add_child(collision)
	return body


static func _slab(size: Vector3, at: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(&"matter", Matter.Kind.WOOD)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	body.add_child(collision)
	return body
