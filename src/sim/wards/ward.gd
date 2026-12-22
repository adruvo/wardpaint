class_name Ward
extends RefCounted
## One painted ward: where it is, how far the stroke is, how long it lives.

enum Surface { FLOOR, WALL }
enum Stage { PAINTING, LIVE, FADING, GONE }

var id: int = 0
var def: WardDef
var position: Vector3 = Vector3.ZERO
var normal: Vector3 = Vector3.UP
var surface: Surface = Surface.FLOOR
var stage: Stage = Stage.PAINTING
## Seconds since the stroke started.
var age: float = 0.0
## Seconds since it went live.
var live_age: float = 0.0
var fade_left: float = 0.0


## 0 to 1 along the brush stroke.
func stroke_progress() -> float:
	return clampf(age / maxf(def.paint_seconds, 0.001), 0.0, 1.0)


func acts() -> bool:
	return stage == Stage.LIVE or stage == Stage.FADING


## True in the last seconds of its life (it flickers as a warning).
func warning() -> bool:
	if stage == Stage.FADING:
		return true
	return stage == Stage.LIVE and live_age >= def.lifetime - def.warn_seconds


func radius() -> float:
	return def.size * 0.5


## Whether a creature of the given radius standing at point touches the ward.
func touches(point: Vector3, creature_radius: float) -> bool:
	var offset: Vector3 = point - position
	if surface == Surface.FLOOR:
		var flat: Vector2 = Vector2(offset.x, offset.z)
		return flat.length() <= radius() + creature_radius and offset.y > -0.6 and offset.y < 2.2
	var across: float = absf(offset.dot(normal))
	var along: Vector3 = offset - normal * offset.dot(normal)
	var flat_along: float = Vector2(along.x, along.z).length()
	return across <= 0.6 + creature_radius and flat_along <= radius() + creature_radius
