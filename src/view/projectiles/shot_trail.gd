class_name ShotTrail
extends Node3D
## The bear rifle's round leaves a line through the falling snow: a thin pale streak from
## the muzzle to the hit that thins and fades over a second. A small pool, oldest reused.

const POOL_SIZE: int = 4
const SECONDS: float = 1.1
const WIDTH: float = 0.035

var _trails: Array[MeshInstance3D] = []
var _ages: Array[float] = []
var _next: int = 0
var _material: StandardMaterial3D


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_texture = _across()
	_material.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	for index: int in POOL_SIZE:
		var trail: MeshInstance3D = MeshInstance3D.new()
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2(WIDTH, 1.0)
		trail.mesh = quad
		trail.material_override = _material.duplicate()
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trail.visible = false
		add_child(trail)
		_trails.append(trail)
		_ages.append(SECONDS)


## Lays a trail from one point to another, turned to face the eye along its length.
func show_trail(from: Vector3, to: Vector3, eye: Vector3) -> void:
	var length: float = from.distance_to(to)
	if length < 0.5:
		return
	var trail: MeshInstance3D = _trails[_next]
	_ages[_next] = 0.0
	_next = (_next + 1) % POOL_SIZE
	var along: Vector3 = (to - from) / length
	var middle: Vector3 = (from + to) * 0.5
	var facing: Vector3 = (eye - middle).normalized()
	var side: Vector3 = along.cross(facing).normalized()
	if side.length_squared() < 0.5:
		side = along.cross(Vector3.UP).normalized()
	var normal: Vector3 = side.cross(along).normalized()
	trail.global_transform = Transform3D(Basis(side, along * length, normal), middle)
	trail.visible = true


func _process(delta: float) -> void:
	for index: int in POOL_SIZE:
		if _ages[index] >= SECONDS:
			continue
		_ages[index] += delta
		var share: float = 1.0 - clampf(_ages[index] / SECONDS, 0.0, 1.0)
		var trail: MeshInstance3D = _trails[index]
		var material: StandardMaterial3D = trail.material_override
		material.albedo_color = Color(0.93, 0.94, 0.97, 0.8 * share * share)
		trail.visible = share > 0.0


## Soft across the streak, even along it: a line of disturbed snow, not a puff.
static func _across() -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 32
	texture.height = 4
	return texture
