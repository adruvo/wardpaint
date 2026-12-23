class_name PropParts
extends RefCounted
## The pieces of one prop while it is built: a surface tool per material, the collision
## box (zero size for none), extra collision bodies, the matter for hit sounds and bursts,
## and nodes that move (a mill wheel). VillageProps turns it into nodes.

## Material keys: "wood" (snowy outdoor wood), "wood_plain", "wood_pale", "wood_grey",
## "straw" (strands, its own shader), or any kind Materials.plain knows.
const STRAW_SHADER: Shader = preload("res://assets/shaders/straw.gdshader")

static var _straw: ShaderMaterial

var size: Vector3 = Vector3.ONE
## Beyond this distance the prop is not drawn (fog has swallowed it); interiors set less.
var reach: float = 90.0
var matter: Matter.Kind = Matter.Kind.WOOD
var bodies: Array[StaticBody3D] = []
var nodes: Array[Node3D] = []

var _tools: Dictionary[StringName, SurfaceTool] = {}


func tool(material: StringName) -> SurfaceTool:
	if not _tools.has(material):
		_tools[material] = MeshKit.begin()
	return _tools[material]


## Adds a box collider of its own (when one box for the whole prop is not enough).
func solid(box_size: Vector3, at: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(&"matter", matter)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = box_size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.transform = Transform3D(basis, at)
	body.add_child(collision)
	bodies.append(body)


## One mesh instance per material that got any geometry.
func meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for key: StringName in _tools:
		var mesh: ArrayMesh = MeshKit.finish(_tools[key], material(key))
		if mesh.get_surface_count() == 0:
			continue
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.name = String(key)
		instance.mesh = mesh
		instance.visibility_range_end = reach
		instance.visibility_range_end_margin = 4.0
		result.append(instance)
	return result


static func material(key: StringName) -> Material:
	match key:
		&"wood":
			return Materials.wood(&"snowy")
		&"wood_plain":
			return Materials.wood(&"plain")
		&"wood_pale":
			return Materials.wood(&"pale")
		&"wood_grey":
			return Materials.wood(&"grey")
		&"straw":
			if _straw == null:
				_straw = ShaderMaterial.new()
				_straw.shader = STRAW_SHADER
			return _straw
	return Materials.plain(key)


## A shape turned around the y axis from a profile of (radius, height) points, bottom to
## top, with a little wobble so it does not look machined. Closed at the top when the last
## radius is zero.
static func lathe(
	st: SurfaceTool, at: Vector3, profile: Array[Vector2], sides: int, wobble: float = 0.0
) -> void:
	for ring: int in profile.size() - 1:
		var low: Vector2 = profile[ring]
		var high: Vector2 = profile[ring + 1]
		var slope: Vector2 = (high - low).normalized()
		for index: int in sides:
			var corners: Array[Vector3] = []
			var normals: Array[Vector3] = []
			var uvs: Array[Vector2] = []
			for corner: Vector2i in [
				Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)
			]:
				var point: Vector2 = low if corner.y == 0 else high
				var angle: float = TAU * float(index + corner.x) / sides
				var shake: float = 1.0 + wobble * sin(angle * 3.0 + point.y * 7.0)
				var direction: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
				corners.append(at + direction * point.x * shake + Vector3.UP * point.y)
				normals.append((direction * slope.y - Vector3.UP * slope.x).normalized())
				uvs.append(Vector2(angle * maxf(point.x, 0.2), point.y))
			for corner: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(normals[corner])
				st.set_uv(uvs[corner])
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(corners[corner])
