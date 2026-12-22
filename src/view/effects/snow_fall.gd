class_name SnowFall
extends Node3D
## Falling snow that stays around the viewer: the emitter follows the target in steps,
## so flakes already in the air keep their world positions (no swimming with the camera).

const STEP: float = 6.0
const HEIGHT: float = 9.0

var target: Node3D

var _particles: GPUParticles3D


func _ready() -> void:
	_particles = ParticleKit.make(ParticleKit.Kind.SNOW_FALL)
	add_child(_particles)


func _process(_delta: float) -> void:
	if target == null:
		return
	var at: Vector3 = target.global_position
	var snapped_at: Vector3 = Vector3(snappedf(at.x, STEP), at.y + HEIGHT, snappedf(at.z, STEP))
	if not snapped_at.is_equal_approx(_particles.global_position):
		_particles.global_position = snapped_at
