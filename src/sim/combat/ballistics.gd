class_name Ballistics
extends RefCounted
## Aiming a throw that falls: the direction at a launch speed that lands on a point,
## along the low arc (the vodník's water jet, the striga's curse bolt), straight at it
## without gravity (the bludička's spark). The flight list scales speed and gravity
## together (difficulty, knots), so the arc keeps its shape.


## Launch direction from `from` to `to` at `speed` under `gravity`. Out of reach it throws
## at 45 degrees, the farthest it can.
static func direction(from: Vector3, to: Vector3, speed: float, gravity: float) -> Vector3:
	var offset: Vector3 = to - from
	var flat: Vector3 = Vector3(offset.x, 0.0, offset.z)
	var distance: float = flat.length()
	if distance < 0.001:
		return Vector3.UP if offset.y >= 0.0 else Vector3.DOWN
	var ahead: Vector3 = flat / distance
	if gravity <= 0.0:
		return offset.normalized()
	var speed2: float = speed * speed
	var root: float = (
		speed2 * speed2 - gravity * (gravity * distance * distance + 2.0 * offset.y * speed2)
	)
	var angle: float = PI * 0.25
	if root >= 0.0:
		angle = atan((speed2 - sqrt(root)) / (gravity * distance))
	return (ahead * cos(angle) + Vector3.UP * sin(angle)).normalized()
