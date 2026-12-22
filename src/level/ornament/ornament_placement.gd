class_name OrnamentPlacement
extends RefCounted
## One painted figure on a wall, in metres of that wall (u along, v up from the sill log).

var motif: StringName = &""
var center: Vector2 = Vector2.ZERO
var size: Vector2 = Vector2.ONE
## Radians; motifs only.
var rotation: float = 0.0
## Bands repeat along their long side.
var band: bool = false


static func make(
	motif_id: StringName, at: Vector2, extent: Vector2, is_band: bool = false
) -> OrnamentPlacement:
	var placement: OrnamentPlacement = OrnamentPlacement.new()
	placement.motif = motif_id
	placement.center = at
	placement.size = extent
	placement.band = is_band
	return placement


func rect() -> Rect2:
	return Rect2(center - size * 0.5, size)
