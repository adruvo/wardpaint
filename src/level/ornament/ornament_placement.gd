class_name OrnamentPlacement
extends RefCounted
## One painted figure on a wall, in metres of that wall (u along, v up from the sill log).

var motif: StringName = &""
var center: Vector2 = Vector2.ZERO
var size: Vector2 = Vector2.ONE
## Radians, counter-clockwise on the wall; turns bands too (gable rakes, eave teeth).
var rotation: float = 0.0
## Bands repeat along their long side.
var band: bool = false


static func make(
	motif_id: StringName, at: Vector2, extent: Vector2, is_band: bool = false, angle: float = 0.0
) -> OrnamentPlacement:
	var placement: OrnamentPlacement = OrnamentPlacement.new()
	placement.motif = motif_id
	placement.center = at
	placement.size = extent
	placement.band = is_band
	placement.rotation = angle
	return placement


## The unturned rectangle; equal to bounds() when rotation is 0 or a half turn.
func rect() -> Rect2:
	return Rect2(center - size * 0.5, size)


## The four corners on the wall, turned by the rotation.
func corners() -> PackedVector2Array:
	var half: Vector2 = size * 0.5
	var result: PackedVector2Array = PackedVector2Array()
	for corner: Vector2 in [
		Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)
	]:
		result.append(center + corner.rotated(rotation))
	return result


## The axis aligned box around the turned figure.
func bounds() -> Rect2:
	var points: PackedVector2Array = corners()
	var area: Rect2 = Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		area = area.expand(point)
	return area
