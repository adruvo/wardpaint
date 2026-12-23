class_name GridWorldQuery
extends WorldQuery
## A small world for unit tests: blocked 1 m cells on the ground plane, walls of any
## height. Line of sight is blocked when the segment passes a blocked cell.

var blocked: Dictionary[Vector2i, bool] = {}


func block(cell: Vector2i) -> void:
	blocked[cell] = true


func block_line(from: Vector2i, to: Vector2i) -> void:
	var steps: int = maxi(absi(to.x - from.x), absi(to.y - from.y))
	for index: int in steps + 1:
		var t: float = float(index) / float(maxi(steps, 1))
		block(Vector2i(roundi(lerpf(from.x, to.x, t)), roundi(lerpf(from.y, to.y, t))))


func line_of_sight(from: Vector3, to: Vector3) -> bool:
	var length: float = Vector2(to.x - from.x, to.z - from.z).length()
	var samples: int = maxi(ceili(length * 4.0), 1)
	for index: int in samples + 1:
		var point: Vector3 = from.lerp(to, float(index) / float(samples))
		if blocked.has(Vector2i(floori(point.x), floori(point.z))):
			return false
	return true


## The ground plane at y = 0 (snow) and the blocked cells as walls (wood) of any height.
func ray(from: Vector3, to: Vector3, _mask: int, _exclude: Array[RID] = []) -> HitInfo:
	var length: float = from.distance_to(to)
	var samples: int = maxi(ceili(length * 8.0), 1)
	var previous: Vector3 = from
	for index: int in range(1, samples + 1):
		var point: Vector3 = from.lerp(to, float(index) / float(samples))
		if point.y <= 0.0 and previous.y > 0.0:
			var t: float = previous.y / maxf(previous.y - point.y, 0.000001)
			return _hit(previous.lerp(point, t), Vector3.UP, Matter.Kind.SNOW)
		var cell: Vector2i = Vector2i(floori(point.x), floori(point.z))
		if blocked.has(cell) and not blocked.has(Vector2i(floori(previous.x), floori(previous.z))):
			var way: Vector3 = point - previous
			var normal: Vector3 = Vector3(-signf(way.x), 0.0, 0.0)
			if floori(point.x) == floori(previous.x):
				normal = Vector3(0.0, 0.0, -signf(way.z))
			return _hit(previous, normal, Matter.Kind.WOOD)
		previous = point
	return null


static func _hit(point: Vector3, normal: Vector3, matter: Matter.Kind) -> HitInfo:
	var hit: HitInfo = HitInfo.new()
	hit.point = point
	hit.normal = normal
	hit.matter = matter
	return hit
