class_name AimAssist
extends RefCounted
## Pad aim assist as described by the Witchfire team (docs/gdd.md, "Pad aiming"):
## friction slows the stick near a creature, magnetism bends hitscan shots a little toward
## it. No snapping, no rotation that follows targets. Never used with mouse or gyro.

enum Strength { OFF, LOW, STANDARD, HIGH }

const FRICTION_INNER_DEGREES: float = 2.5
const FRICTION_OUTER_DEGREES: float = 6.0
const FRICTION_SLOWEST: float = 0.5
const MAGNET_DEGREES: float = 1.5
const SCALE: Array[float] = [0.0, 0.5, 1.0, 1.4]


static func scale_of(strength: Strength) -> float:
	return SCALE[clampi(int(strength), 0, SCALE.size() - 1)]


## Multiplier of the stick's look speed: 0.5 inside the inner cone around any creature
## core, easing back to 1 at the outer cone. `cores` are positions, seen from `eye`.
static func friction(
	eye: Vector3, aim: Vector3, cores: PackedVector3Array, strength: Strength
) -> float:
	var amount: float = scale_of(strength)
	if amount <= 0.0:
		return 1.0
	var nearest: float = _nearest_angle(eye, aim, cores)
	if nearest >= FRICTION_OUTER_DEGREES:
		return 1.0
	var t: float = clampf(
		(nearest - FRICTION_INNER_DEGREES) / (FRICTION_OUTER_DEGREES - FRICTION_INNER_DEGREES),
		0.0,
		1.0
	)
	var slow: float = lerpf(FRICTION_SLOWEST, 1.0, t * t * (3.0 - 2.0 * t))
	return lerpf(1.0, slow, minf(amount, 1.0))


## The shot direction bent toward the nearest core inside the magnet cone, else the aim.
## The caller passes only cores in line of sight.
static func magnetised(
	eye: Vector3, aim: Vector3, cores: PackedVector3Array, strength: Strength
) -> Vector3:
	var cone: float = deg_to_rad(MAGNET_DEGREES * scale_of(strength))
	if cone <= 0.0:
		return aim
	var best: Vector3 = aim
	var best_angle: float = cone
	for core: Vector3 in cores:
		var to_core: Vector3 = (core - eye).normalized()
		var angle: float = aim.angle_to(to_core)
		if angle < best_angle:
			best_angle = angle
			best = to_core
	return best


static func _nearest_angle(eye: Vector3, aim: Vector3, cores: PackedVector3Array) -> float:
	var nearest: float = 180.0
	for core: Vector3 in cores:
		var angle: float = rad_to_deg(aim.angle_to((core - eye).normalized()))
		nearest = minf(nearest, angle)
	return nearest
