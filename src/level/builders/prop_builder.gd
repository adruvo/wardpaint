class_name PropBuilder
extends RefCounted
## Builds fences, lanterns, fir forests, the stream ice and small props of a level from
## their layout entries, each with collision and a matter for hit sounds and bursts.

const FENCE_HEIGHT: float = 1.0
const POST_STEP: float = 2.0

var terrain: Terrain


func _init(level_terrain: Terrain) -> void:
	terrain = level_terrain


## A fence along points [[x, z], ...]; 1.0 m high, jumpable (gdd: jump clears 1.0 m).
func fence(entry: Dictionary) -> Node3D:
	var points: PackedVector3Array = LevelData.points(entry, "points")
	var height: float = LevelData.num(entry, "height", FENCE_HEIGHT)
	var root: Node3D = Node3D.new()
	root.name = LevelData.text(entry, "id", "fence")
	var st: SurfaceTool = MeshKit.begin()
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(&"matter", Matter.Kind.WOOD)
	for index: int in points.size() - 1:
		var a: Vector3 = _ground(points[index])
		var b: Vector3 = _ground(points[index + 1])
		var length: float = a.distance_to(b)
		var steps: int = maxi(1, ceili(length / POST_STEP))
		var direction: Vector3 = (b - a).normalized()
		var basis: Basis = Basis.looking_at(direction, Vector3.UP)
		for step: int in steps + 1:
			if step == 0 and index > 0:
				continue
			var at: Vector3 = a.lerp(b, float(step) / steps)
			var lean: Vector3 = direction.cross(Vector3.UP) * sin(at.x * 3.1 + at.z) * 0.06
			var top: Vector3 = at + Vector3.UP * (height + 0.12) + lean
			MeshKit.log_piece(st, at - Vector3.UP * 0.2, top, 0.075, 0.0, 0.0, 0, Vector3.UP)
		var rails: Array[float] = [0.4, 0.85]
		if height >= 1.3:
			rails = [0.3, 0.72, 1.2]
		for rail: float in rails:
			var sag: Vector3 = Vector3.UP * (height * rail)
			var droop: float = 0.03 * sin(a.x + b.z + rail * 5.0)
			MeshKit.log_piece(
				st, a + sag, b + sag + Vector3.UP * droop, 0.05, 0.0, 0.0, 0, Vector3.UP
			)
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = Vector3(0.2, height, length)
		var collision: CollisionShape3D = CollisionShape3D.new()
		collision.shape = shape
		collision.transform = Transform3D(basis, (a + b) * 0.5 + Vector3.UP * height * 0.5)
		body.add_child(collision)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = MeshKit.finish(st, Materials.wood(&"grey"))
	root.add_child(mesh)
	root.add_child(body)
	return root


## A lantern on a post (kind "post") or on a hook at a height (kind "hang").
func lantern(entry: Dictionary) -> Node3D:
	var node: Lantern = Lantern.new()
	node.name = LevelData.text(entry, "id", "lantern")
	node.lit = LevelData.flag(entry, "lit", true)
	node.energy = LevelData.num(entry, "energy", 2.2)
	node.light_range = LevelData.num(entry, "range", 8.0)
	node.swing_degrees = LevelData.num(entry, "swing", 0.0)
	node.casts_shadow = LevelData.flag(entry, "shadow", false)
	var at: Vector3 = LevelData.vec3(entry, "at")
	var hang: float = LevelData.num(entry, "height", 2.3)
	var ground: Vector3 = _ground(at)
	node.position = ground + Vector3.UP * hang
	if LevelData.text(entry, "kind", "post") != "post":
		return node
	var root: Node3D = Node3D.new()
	root.name = node.name + "Post"
	# A round post with a plate on top; the lantern stands on the plate.
	var seat: float = hang + 0.1 + LanternMesh.FOOT
	var st: SurfaceTool = MeshKit.begin()
	MeshKit.log_piece(
		st,
		ground - Vector3.UP * 0.2,
		ground + Vector3.UP * (seat - 0.05),
		0.065,
		0.0,
		0.0,
		0,
		Vector3.ZERO
	)
	MeshKit.box(
		st,
		Transform3D(Basis.IDENTITY, ground + Vector3.UP * (seat - 0.025)),
		Vector3(0.22, 0.05, 0.22)
	)
	var post: MeshInstance3D = MeshInstance3D.new()
	post.mesh = MeshKit.finish(st, Materials.wood(&"snowy"))
	root.add_child(post)
	root.add_child(
		_solid(Vector3(0.2, hang, 0.2), ground + Vector3.UP * hang * 0.5, Matter.Kind.WOOD)
	)
	node.position = ground + Vector3(0.0, hang + 0.1, 0.0)
	root.add_child(node)
	return root


## Firs scattered in an area or at points, as one MultiMesh with trunk colliders.
func forest(entry: Dictionary) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = LevelData.text(entry, "id", "forest")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(LevelData.num(entry, "seed", 3.0))
	var places: Array[Transform3D] = []
	var corner: Vector3 = LevelData.vec3(entry, "from")
	var far: Vector3 = LevelData.vec3(entry, "to")
	var count: int = int(LevelData.num(entry, "count", 20.0))
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(&"matter", Matter.Kind.WOOD)
	for index: int in count:
		var x: float = rng.randf_range(corner.x, far.x)
		var z: float = rng.randf_range(corner.z, far.z)
		var scale: float = rng.randf_range(0.8, 1.5)
		var basis: Basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale)
		places.append(Transform3D(basis, _ground(Vector3(x, 0, z)) - Vector3.UP * 0.2))
		body.add_child(_shape(Vector3(0.6, 4.0, 0.6), _ground(Vector3(x, 0, z)) + Vector3.UP * 2.0))
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = FirMesh.build()
	multimesh.instance_count = places.size()
	for index: int in places.size():
		multimesh.set_instance_transform(index, places[index])
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	root.add_child(instance)
	root.add_child(body)
	return root


## Ice over the stream: a dark glossy sheet at the given height, slippery to walk on.
func ice(points: PackedVector3Array, width: float, height: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "StreamIce"
	var st: SurfaceTool = MeshKit.begin()
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(&"matter", Matter.Kind.ICE)
	body.set_meta(&"surface", GroundReport.Surface.ICE)
	for index: int in points.size() - 1:
		var a: Vector3 = Vector3(points[index].x, height, points[index].z)
		var b: Vector3 = Vector3(points[index + 1].x, height, points[index + 1].z)
		var basis: Basis = Basis.looking_at((b - a).normalized(), Vector3.UP)
		var size: Vector3 = Vector3(width + 1.5, 0.1, a.distance_to(b) + width * 0.5)
		MeshKit.box(st, Transform3D(basis, (a + b) * 0.5), size)
		body.add_child(_shape(size, (a + b) * 0.5, basis))
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = MeshKit.finish(st, Materials.plain(&"ice"))
	root.add_child(mesh)
	root.add_child(body)
	return root


func _ground(point: Vector3) -> Vector3:
	return Vector3(point.x, terrain.height_at(point.x, point.z), point.z)


static func _shape(size: Vector3, at: Vector3, basis: Basis = Basis.IDENTITY) -> CollisionShape3D:
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.transform = Transform3D(basis, at)
	return collision


static func _solid(size: Vector3, at: Vector3, matter: Matter.Kind) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(&"matter", matter)
	body.add_child(_shape(size, at))
	return body
