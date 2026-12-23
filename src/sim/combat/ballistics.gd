class_name Ballistics
extends RefCounted
## Where to throw a projectile so it reaches a point: straight at it without gravity, on
## the low arc with gravity, or at 45 degrees (the farthest throw) when it is out of reach.


static func launch_direction(from: Vector3, to: Vector3, speed: float, gravity: float) -> Vector3:
	var offset: Vector3 = to - from
	if gravity <= 0.0 or speed <= 0.0:
		return offset.normalized() if offset.length_squared() > 0.000001 else Vector3.FORWARD
	var flat: Vector3 = Vector3(offset.x, 0.0, offset.z)
	var reach: float = flat.length()
	var ahead: Vector3 = flat / reach if reach > 0.0001 else Vector3.FORWARD
	if reach < 0.0001:
		return Vector3.UP if offset.y >= 0.0 else Vector3.DOWN
	var rise: float = offset.y
	var speed2: float = speed * speed
	var root: float = speed2 * speed2 - gravity * (gravity * reach * reach + 2.0 * rise * speed2)
	var angle: float = PI * 0.25
	if root >= 0.0:
		angle = atan((speed2 - sqrt(root)) / (gravity * reach))
	return (ahead * cos(angle) + Vector3.UP * sin(angle)).normalized()
