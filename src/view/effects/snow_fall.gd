class_name SnowFall
extends Node3D
## Falling snow that stays around the viewer, and the spindrift: wisps of snow the wind
## lifts off the ground and drives along it at knee height. Both emitters follow the target
## in steps, so flakes already in the air keep their world positions (no swimming with the
## camera).

const STEP: float = 6.0
const HEIGHT: float = 9.0
## The ground drift starts this far under the eye (the eye is about 1.6 m up).
const DRIFT_DEPTH: float = 1.55
const DRIFT_WIDTH: float = 26.0
const WIND: Vector3 = Vector3(0.95, 0.0, 0.3)

var target: Node3D

var _particles: GPUParticles3D
var _drift: GPUParticles3D


func _ready() -> void:
	_particles = ParticleKit.make(ParticleKit.Kind.SNOW_FALL)
	add_child(_particles)
	_drift = spindrift()
	add_child(_drift)


func _process(_delta: float) -> void:
	if target == null:
		return
	var at: Vector3 = target.global_position
	var snapped_at: Vector3 = Vector3(snappedf(at.x, STEP), at.y + HEIGHT, snappedf(at.z, STEP))
	if not snapped_at.is_equal_approx(_particles.global_position):
		_particles.global_position = snapped_at
	var low: Vector3 = Vector3(snapped_at.x, snappedf(at.y - DRIFT_DEPTH, 0.5), snapped_at.z)
	if not low.is_equal_approx(_drift.global_position):
		_drift.global_position = low


## Soft wisps that skim the snow with the wind, fading in and out so none pops.
static func spindrift() -> GPUParticles3D:
	var particles: GPUParticles3D = GPUParticles3D.new()
	particles.name = "Spindrift"
	particles.amount = 120
	particles.lifetime = 3.2
	particles.preprocess = 3.2
	particles.local_coords = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(
		Vector3(-DRIFT_WIDTH, -2.0, -DRIFT_WIDTH),
		Vector3(DRIFT_WIDTH * 2.0, 4.0, DRIFT_WIDTH * 2.0)
	)
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(DRIFT_WIDTH * 0.5, 0.15, DRIFT_WIDTH * 0.5)
	process.direction = WIND.normalized()
	process.spread = 14.0
	process.initial_velocity_min = 2.2
	process.initial_velocity_max = 4.2
	process.gravity = Vector3(0.0, -0.06, 0.0)
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.8
	process.turbulence_noise_scale = 3.0
	process.turbulence_influence_min = 0.05
	process.turbulence_influence_max = 0.2
	process.scale_min = 0.6
	process.scale_max = 1.4
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	gradient.colors = PackedColorArray(
		[
			Color(ParticleKit.SNOW, 0.0),
			Color(ParticleKit.SNOW, 0.22),
			Color(ParticleKit.SNOW, 0.16),
			Color(ParticleKit.SNOW, 0.0)
		]
	)
	var ramp: GradientTexture1D = GradientTexture1D.new()
	ramp.gradient = gradient
	process.color_ramp = ramp
	particles.process_material = process
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.9, 0.3)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	material.albedo_texture = load(ParticleKit.FX + "snow_puff.png")
	quad.material = material
	particles.draw_pass_1 = quad
	return particles
