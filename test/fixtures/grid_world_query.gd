class_name GridWorldQuery
extends WorldQuery
## A small world for unit tests: blocked 1 m cells on the ground plane, walls of any
## height. Line of sight is blocked when the segment passes a blocked cell.

const STEPS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(-1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
	Vector2i(1, 1),
	Vector2i(1, -1),
	Vector2i(-1, 1),
	Vector2i(-1, -1),
]

var blocked: Dictionary[Vector2i, bool] = {}
## Open doorways and gates (WorldQuery.passages) a test sets up.
var open_passages: PackedVector3Array = PackedVector3Array()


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


func passages() -> PackedVector3Array:
	return open_passages


## Straight when nothing blocks the way, else an 8-way grid search (no corner cutting)
## within a margin round both points; ends nearest to an unreachable goal.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	if line_of_sight(from, to):
		return PackedVector3Array([from, to])
	var start: Vector2i = Vector2i(floori(from.x), floori(from.z))
	var goal: Vector2i = Vector2i(floori(to.x), floori(to.z))
	var low: Vector2i = Vector2i(mini(start.x, goal.x) - 8, mini(start.y, goal.y) - 8)
	var high: Vector2i = Vector2i(maxi(start.x, goal.x) + 8, maxi(start.y, goal.y) + 8)
	var came: Dictionary[Vector2i, Vector2i] = {start: start}
	var cost: Dictionary[Vector2i, float] = {start: 0.0}
	var open: Array[Vector2i] = [start]
	var nearest: Vector2i = start
	while not open.is_empty():
		var cell: Vector2i = _cheapest(open, cost, goal)
		open.erase(cell)
		if _gap(cell, goal) < _gap(nearest, goal):
			nearest = cell
		if cell == goal:
			break
		for step: Vector2i in STEPS:
			var next: Vector2i = cell + step
			if next.x < low.x or next.y < low.y or next.x > high.x or next.y > high.y:
				continue
			if blocked.has(next) or blocked.has(Vector2i(next.x, cell.y)):
				continue
			if blocked.has(Vector2i(cell.x, next.y)):
				continue
			var through: float = cost[cell] + Vector2(step).length()
			if cost.has(next) and cost[next] <= through:
				continue
			cost[next] = through
			came[next] = cell
			if not open.has(next):
				open.append(next)
	var cells: Array[Vector2i] = [nearest]
	while cells[0] != start:
		cells.push_front(came[cells[0]])
	var points: PackedVector3Array = PackedVector3Array([from])
	for index: int in range(1, cells.size() - 1):
		points.append(Vector3(cells[index].x + 0.5, from.y, cells[index].y + 0.5))
	points.append(to if nearest == goal else Vector3(nearest.x + 0.5, from.y, nearest.y + 0.5))
	return points


func _cheapest(
	open: Array[Vector2i], cost: Dictionary[Vector2i, float], goal: Vector2i
) -> Vector2i:
	var best: Vector2i = open[0]
	var best_score: float = INF
	for cell: Vector2i in open:
		var score: float = cost[cell] + _gap(cell, goal)
		if score < best_score:
			best = cell
			best_score = score
	return best


static func _gap(a: Vector2i, b: Vector2i) -> float:
	return Vector2(a - b).length()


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
