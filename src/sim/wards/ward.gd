class_name Ward
extends RefCounted
## One painted ward: where it is, how far the stroke is, how long it lives, and what the
## creatures' counters did to it (erased, washed, smeared; docs/gdd.md "Wards" rule 5).

enum Surface { FLOOR, WALL }
enum Stage { PAINTING, LIVE, FADING, GONE }

var id: int = 0
var def: WardDef
var position: Vector3 = Vector3.ZERO
var normal: Vector3 = Vector3.UP
## Direction the motif strip runs in the surface (lines run across the painter's aim).
var along: Vector3 = Vector3.RIGHT
var surface: Surface = Surface.FLOOR
var stage: Stage = Stage.PAINTING
## Seconds since the stroke started.
var age: float = 0.0
## Seconds since it went live.
var live_age: float = 0.0
var fade_left: float = 0.0
## Star: pushes left.
var charges: int = 0
## 0 to 1: how far a striga's grey wash has crept over it; it recedes when she stops.
var erase_progress: float = 0.0
## True from the moment water washed it out: it stops acting and runs away.
var washed: bool = false
## 0 to 1: how smeared it looks (each smear halves the time it has left).
var smear: float = 0.0
## Repel: the side of the strip each creature came from, and when it was last pushed.
var sides: Dictionary[int, float] = {}
var pushed_at: Dictionary[int, float] = {}
## Climbers on it now: each crawl over a wall ward smears it once.
var crawled_by: Dictionary[int, bool] = {}


## 0 to 1 along the brush stroke.
func stroke_progress() -> float:
	return clampf(age / maxf(def.paint_seconds, 0.001), 0.0, 1.0)


func acts() -> bool:
	return (stage == Stage.LIVE or stage == Stage.FADING) and not washed


## True in the last seconds of its life (it flickers as a warning).
func warning() -> bool:
	if stage == Stage.FADING:
		return true
	return stage == Stage.LIVE and live_age >= def.lifetime - def.warn_seconds


func radius() -> float:
	return def.size * 0.5


## Horizontal direction across a floor strip (the way a creature crosses it); the wall's
## normal for a ward on a wall or a door.
func across() -> Vector3:
	if surface == Surface.WALL:
		return Vector3(normal.x, 0.0, normal.z).normalized()
	return Vector3.UP.cross(along).normalized()


## Whether a body of the given radius standing at point touches the ward.
func touches(point: Vector3, body_radius: float) -> bool:
	var offset: Vector3 = point - position
	if surface == Surface.FLOOR:
		if offset.y <= -0.6 or offset.y >= 2.2:
			return false
		if def.shape == WardDef.Shape.LINE:
			var lengthwise: float = absf(offset.dot(along))
			var crosswise: float = absf(offset.dot(across()))
			return (
				lengthwise <= radius() + body_radius and crosswise <= def.half_width() + body_radius
			)
		return Vector2(offset.x, offset.z).length() <= radius() + body_radius
	var depth: float = absf(offset.dot(normal))
	var in_plane: Vector3 = offset - normal * offset.dot(normal)
	var flat_along: float = Vector2(in_plane.x, in_plane.z).length()
	return depth <= 0.6 + body_radius and flat_along <= radius() + body_radius
