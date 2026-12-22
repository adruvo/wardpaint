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
