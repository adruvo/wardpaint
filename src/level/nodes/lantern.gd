class_name Lantern
extends Node3D
## A lantern on a post or a hook: iron frame, warm glass and a real light with a soft
## flicker (art bible "Lighting"). A hanging lantern can swing. A dead lantern is dark.

const COLOR: Color = Color("ffb35c")

var lit: bool = true
var energy: float = 2.2
var light_range: float = 8.0
## Swing amplitude in degrees (0 = still); the first room's lantern swings toward the door.
var swing_degrees: float = 0.0
var casts_shadow: bool = false

var _light: OmniLight3D
var _body: Node3D
var _time: float = 0.0
var _seed: float = 0.0


func _ready() -> void:
	_seed = float(hash(name) % 1000) * 0.37
	_body = Node3D.new()
	add_child(_body)
	var frame: SurfaceTool = MeshKit.begin()
	MeshKit.box(frame, Transform3D(Basis.IDENTITY, Vector3(0, -0.12, 0)), Vector3(0.24, 0.03, 0.24))
	MeshKit.box(frame, Transform3D(Basis.IDENTITY, Vector3(0, -0.5, 0)), Vector3(0.26, 0.04, 0.26))
	for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var at: Vector3 = Vector3(corner.x * 0.11, -0.31, corner.y * 0.11)
		MeshKit.box(frame, Transform3D(Basis.IDENTITY, at), Vector3(0.025, 0.38, 0.025))
	MeshKit.box(frame, Transform3D(Basis.IDENTITY, Vector3(0, -0.06, 0)), Vector3(0.03, 0.12, 0.03))
	var frame_mesh: MeshInstance3D = MeshInstance3D.new()
	frame_mesh.mesh = MeshKit.finish(frame, Materials.plain(&"iron"))
	_body.add_child(frame_mesh)
	var glass: MeshInstance3D = MeshInstance3D.new()
	var glass_mesh: BoxMesh = BoxMesh.new()
	glass_mesh.size = Vector3(0.2, 0.34, 0.2)
	glass.mesh = glass_mesh
	glass.position = Vector3(0, -0.31, 0)
	glass.material_override = Materials.plain(&"lantern_glass" if lit else &"lantern_dead")
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(glass)
	if lit:
		_light = OmniLight3D.new()
		_light.light_color = COLOR
		_light.light_energy = energy
		_light.omni_range = light_range
		_light.omni_attenuation = 1.3
		_light.shadow_enabled = casts_shadow
		_light.distance_fade_enabled = true
		_light.distance_fade_begin = 45.0
		_light.distance_fade_length = 15.0
		_light.position = Vector3(0, -0.31, 0)
		_body.add_child(_light)


func _process(delta: float) -> void:
	_time += delta
	if swing_degrees > 0.0:
		_body.rotation.x = deg_to_rad(swing_degrees) * sin(_time * 1.9)
		_body.rotation.z = deg_to_rad(swing_degrees * 0.3) * sin(_time * 1.3 + 0.7)
	if _light != null:
		var flicker: float = (
			0.9 + 0.06 * sin(_time * 7.3 + _seed) + 0.04 * sin(_time * 17.9 + _seed * 2.0)
		)
		_light.light_energy = energy * flicker
