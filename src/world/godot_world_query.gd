class_name GodotWorldQuery
extends WorldQuery
## Answers the rules' geometry questions with the physics server of the running level.

var _space: PhysicsDirectSpaceState3D
var _map: RID


func _init(space: PhysicsDirectSpaceState3D, navigation_map: RID) -> void:
	_space = space
	_map = navigation_map


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(_map, from, to, true)


## The doorway and gate links of the navigation map (LevelBuilder) that are enabled.
func passages() -> PackedVector3Array:
	var found: PackedVector3Array = PackedVector3Array()
	for link: RID in NavigationServer3D.map_get_links(_map):
		if NavigationServer3D.link_get_enabled(link):
			var start: Vector3 = NavigationServer3D.link_get_start_position(link)
			var end: Vector3 = NavigationServer3D.link_get_end_position(link)
			found.append((start + end) * 0.5)
	return found


func line_of_sight(from: Vector3, to: Vector3) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, to, WORLD_MASK
	)
	return _space.intersect_ray(query).is_empty()


## First thing a ray meets, as HitInfo, or null. Creatures report their id.
func ray(from: Vector3, to: Vector3, mask: int, exclude: Array[RID] = []) -> HitInfo:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, mask)
	query.exclude = exclude
	var result: Dictionary = _space.intersect_ray(query)
	if result.is_empty():
		return null
	var hit: HitInfo = HitInfo.new()
	hit.point = result["position"]
	hit.normal = result["normal"]
	hit.distance = from.distance_to(hit.point)
	hit.direction = (to - from).normalized()
	var collider: Object = result["collider"]
	if collider is CreatureBody:
		var body: CreatureBody = collider
		hit.creature_id = body.creature_id
		hit.matter = body.matter
	elif collider != null and collider.has_meta(&"matter"):
		var matter: int = collider.get_meta(&"matter", 0)
		hit.matter = matter as Matter.Kind if Matter.Kind.values().has(matter) else Matter.Kind.SNOW
	else:
		hit.matter = Matter.Kind.SNOW
	if collider is Node:
		var node: Node = collider
		hit.collider_path = node.get_path()
	hit.rid = result["rid"]
	return hit


## Where the aim ray meets a surface that can take paint, for the ward brush.
func surface(from: Vector3, direction: Vector3, reach: float) -> SurfaceReport:
	var hit: HitInfo = ray(from, from + direction * reach, WORLD_MASK)
	if hit == null:
		return SurfaceReport.new()
	var report: SurfaceReport = SurfaceReport.at(hit.point, hit.normal, hit.distance)
	report.paintable = hit.matter != Matter.Kind.ICE
	report.aim = direction
	return report
