class_name FirMesh
extends RefCounted
## A snowy fir: trunk and five drooping tiers, dark needles with snow on the upper faces.

static var _mesh: ArrayMesh


static func build() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var needles: SurfaceTool = MeshKit.begin()
	var snow: SurfaceTool = MeshKit.begin()
	var tiers: int = 5
	for tier: int in tiers:
		var share: float = float(tier) / tiers
		var bottom: float = 0.8 + share * 4.6
		var radius: float = 2.0 * (1.0 - share * 0.8)
		var top: float = bottom + 1.6 - share * 0.4
		_cone(needles, bottom, top, radius, 9, 0.35)
		_cone(snow, bottom + 0.12, top + 0.02, radius * 0.86, 9, 0.2)
	var trunk: SurfaceTool = MeshKit.begin()
	MeshKit.box(trunk, Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0)), Vector3(0.3, 1.2, 0.3))
	var mesh: ArrayMesh = MeshKit.finish(needles, Materials.plain(&"fir"))
	snow.generate_tangents()
	snow.commit(mesh)
	mesh.surface_set_material(1, Materials.plain(&"fir_snow"))
	trunk.generate_tangents()
	trunk.commit(mesh)
	mesh.surface_set_material(2, Materials.wood(&"plain"))
	_mesh = mesh
	return _mesh


## A drooping cone: the rim hangs below the base ring by droop metres.
static func _cone(
	st: SurfaceTool, bottom: float, top: float, radius: float, sides: int, droop: float
) -> void:
	var apex: Vector3 = Vector3(0, top, 0)
	for index: int in sides:
		var a: float = TAU * index / sides
		var b: float = TAU * (index + 1) / sides
		var jag: float = 1.0 + 0.12 * sin(float(index) * 2.3)
		var pa: Vector3 = Vector3(cos(a) * radius * jag, bottom - droop, sin(a) * radius * jag)
		var pb: Vector3 = Vector3(cos(b) * radius, bottom - droop, sin(b) * radius)
		var points: Array[Vector3] = [apex, pb, pa]
		var uvs: Array[Vector2] = [Vector2(0.5, 0), Vector2(1, 1), Vector2(0, 1)]
		MeshKit.triangle(st, points, uvs, 0, 0.0)
		var center: Vector3 = Vector3(0, bottom + 0.1, 0)
		MeshKit.triangle(st, [center, pa, pb], uvs, 0, 0.0)
