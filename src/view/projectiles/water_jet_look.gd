class_name WaterJetLook
extends Node3D
## A water jet in flight (the vodník's): a stretched, glassy lump of water with a tail of
## drops falling off behind it. Built in code; ProjectileView points it along its flight.
## The mesh, its material and the tail are built once and shared by every jet: a vodník
## throws often, and new resources on each throw cost frames.

const WATER: Color = Color(0.55, 0.7, 0.78, 0.55)
const LENGTH: float = 0.9
const RADIUS: float = 0.17

static var _capsule: CapsuleMesh
static var _tail: PackedScene


func _ready() -> void:
	if _capsule == null:
		_build()
	var lump: MeshInstance3D = MeshInstance3D.new()
	lump.mesh = _capsule
	lump.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The capsule's long axis is Y; the jet flies along -Z.
	lump.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	add_child(lump)
	var tail: GPUParticles3D = _tail.instantiate() as GPUParticles3D
	add_child(tail)
	tail.emitting = true


static func _build() -> void:
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = RADIUS
	capsule.height = LENGTH
	var water: StandardMaterial3D = StandardMaterial3D.new()
	water.albedo_color = WATER
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.05
	water.metallic_specular = 0.9
	water.rim_enabled = true
	water.rim = 0.6
	water.emission_enabled = true
	water.emission = Color(0.1, 0.16, 0.2)
	capsule.material = water
	_capsule = capsule
	var tail: GPUParticles3D = ParticleKit.spray(
		40, 0.5, "droplet.png", CreatureBursts.WATER, 0.06, 0.8, 9.0, -0.4
	)
	tail.one_shot = false
	tail.explosiveness = 0.0
	tail.position = Vector3(0.0, 0.0, LENGTH * 0.4)
	var process: ParticleProcessMaterial = tail.process_material
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = RADIUS
	process.angle_min = 0.0
	process.angle_max = 0.0
	process.angular_velocity_min = 0.0
	process.angular_velocity_max = 0.0
	tail.emitting = false
	_tail = PackedScene.new()
	var packed: Error = _tail.pack(tail)
	if packed != OK:
		push_error("Water jet tail could not be packed (%s)" % error_string(packed))
	tail.free()
