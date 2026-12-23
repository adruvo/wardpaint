class_name LevelBuilder
extends RefCounted
## Turns a level layout into a LevelWorld: terrain, ice, houses with their ornaments and
## doors, fences and gates, forests, props, lanterns and lights, footprint trails, pickups,
## boards, trigger zones, spawn points, the night environment. See content/levels/README.md
## for the layout fields.

## How far a doorway link reaches out of and into a house from the middle of its doorway.
const DOORWAY_REACH: float = 1.3

var pickup_defs: Dictionary[StringName, PickupDef] = {}


func _init() -> void:
	pickup_defs = ContentLibrary.pickups()


func build(data: LevelData) -> LevelWorld:
	var world: LevelWorld = LevelWorld.new()
	world.name = "Level"
	world.data = data
	world.terrain = Terrain.from_layout(data.section("terrain"))
	world.add_child(world.terrain.build_mesh())
	world.add_child(world.terrain.build_body())
	world.night = NightEnvironment.new()
	world.night.name = "Night"
	world.add_child(world.night)
	world.night.setup(data.section("light"))
	var props: PropBuilder = PropBuilder.new(world.terrain)
	var village: VillageProps = VillageProps.new(world.terrain)
	var houses: LogHouseBuilder = LogHouseBuilder.new()
	for bed: Terrain.StreamBed in world.terrain.streams:
		world.add_child(props.ice(bed.points, bed.width, bed.ice))
	for entry: Dictionary in data.items("houses"):
		var at: Vector3 = LevelData.vec3(entry, "at")
		var house: Node3D = houses.build(entry, world.terrain.height_at(at.x, at.z))
		world.add_child(house)
		_door(world, house, entry)
	for entry: Dictionary in data.items("fences"):
		world.add_child(props.fence(entry))
	for entry: Dictionary in data.items("forests"):
		world.add_child(props.forest(entry))
	for entry: Dictionary in data.items("props"):
		world.add_child(village.build(entry))
	for entry: Dictionary in data.items("lanterns"):
		world.add_child(props.lantern(entry))
	for entry: Dictionary in data.items("lights"):
		world.add_child(props.light(entry))
	for entry: Dictionary in data.items("trails"):
		world.add_child(FootprintTrail.build(entry, world.terrain))
	for entry: Dictionary in data.items("gates"):
		_gate(world, props, entry)
	for entry: Dictionary in data.items("boards"):
		_board(world, entry)
	for entry: Dictionary in data.items("pickups"):
		_pickup(world, entry)
	for entry: Dictionary in data.items("zones"):
		_zone(world, entry)
	for entry: Dictionary in data.items("spawns"):
		var at: Vector3 = LevelData.vec3(entry, "at")
		var ground: Vector3 = Vector3(at.x, _floor(world, entry, at), at.z)
		world.spawns[StringName(LevelData.text(entry, "id"))] = [
			ground, deg_to_rad(LevelData.num(entry, "yaw", 0.0))
		]
	return world


func _floor(world: LevelWorld, entry: Dictionary, at: Vector3) -> float:
	if entry.has("y"):
		return LevelData.num(entry, "y", 0.0)
	return world.terrain.surface_at(at.x, at.z)


func _door(world: LevelWorld, house: Node3D, entry: Dictionary) -> void:
	if not entry.has("door"):
		return
	var door_entry: Dictionary = LevelData.dict(entry, "door")
	var size: Vector3 = LevelData.vec3(entry, "size", Vector3(6, 0, 5))
	var wall: int = int(LevelData.num(door_entry, "wall", 0.0))
	var frame: Array[Vector3] = LogHouseBuilder.wall_frame(wall, size.x, size.z)
	var length: float = size.x if wall % 2 == 0 else size.z
	var width: float = LevelData.num(door_entry, "width", 1.1)
	var middle: float = length * 0.5 + LevelData.num(door_entry, "offset", 0.0)
	var link: NavigationLink3D = _doorway(frame[0] + frame[1] * middle, frame[2])
	house.add_child(link)
	if not door_entry.has("leaf"):
		return
	var start: float = middle - width * 0.5
	var door: DoorNode = DoorNode.new()
	door.door_id = StringName(LevelData.text(door_entry, "leaf"))
	door.name = String(door.door_id)
	door.key = StringName(LevelData.text(door_entry, "key"))
	door.width = width
	door.position = frame[0] + frame[1] * start
	door.basis = Basis(frame[1], Vector3.UP, frame[2])
	house.add_child(door)
	world.doors[door.door_id] = door
	_link_to(link, door)


## A navigation link through a doorway (the baked mesh stops short of the narrow opening),
## so creatures follow the player in and out of houses and through gates.
static func _doorway(middle: Vector3, outward: Vector3) -> NavigationLink3D:
	var link: NavigationLink3D = NavigationLink3D.new()
	link.name = "Doorway"
	link.bidirectional = true
	link.start_position = middle + outward * DOORWAY_REACH + Vector3.UP * 0.1
	link.end_position = middle - outward * DOORWAY_REACH + Vector3.UP * 0.1
	return link


## A doorway with a door is passable only while the door stands open.
static func _link_to(link: NavigationLink3D, door: DoorNode) -> void:
	link.enabled = door.is_open
	door.opened.connect(func(_door: DoorNode) -> void: link.enabled = true)
	door.shut.connect(func(_door: DoorNode) -> void: link.enabled = false)


## A plank gate between two posts in a fence line; with a key it is locked.
func _gate(world: LevelWorld, props: PropBuilder, entry: Dictionary) -> void:
	var gate: Node3D = props.gate_posts(entry)
	world.add_child(gate)
	var width: float = LevelData.num(entry, "width", 2.4)
	var door: DoorNode = DoorNode.new()
	door.door_id = StringName(LevelData.text(entry, "id"))
	door.name = String(door.door_id)
	door.key = StringName(LevelData.text(entry, "key"))
	door.width = width
	door.height = LevelData.num(entry, "height", 1.9)
	door.position = Vector3(-width * 0.5, 0.0, 0.0)
	gate.add_child(door)
	world.doors[door.door_id] = door
	var link: NavigationLink3D = _doorway(Vector3.ZERO, Vector3.BACK)
	gate.add_child(link)
	_link_to(link, door)


func _board(world: LevelWorld, entry: Dictionary) -> void:
	var board: Smashable = Smashable.new()
	board.smash_id = StringName(LevelData.text(entry, "id"))
	board.name = String(board.smash_id)
	board.size = LevelData.vec3(entry, "size", Vector3(1.2, 1.2, 0.1))
	var at: Vector3 = LevelData.vec3(entry, "at")
	board.position = Vector3(at.x, _floor(world, entry, at) + board.size.y * 0.5, at.z)
	board.rotation.y = deg_to_rad(LevelData.num(entry, "yaw", 0.0))
	world.add_child(board)
	world.smashables[board.smash_id] = board


func _pickup(world: LevelWorld, entry: Dictionary) -> void:
	var kind: StringName = StringName(LevelData.text(entry, "pickup"))
	if not pickup_defs.has(kind):
		push_error("Level pickup of unknown kind %s" % kind)
		return
	var node: PickupNode = PickupNode.new()
	node.setup(pickup_defs[kind], StringName(LevelData.text(entry, "id")))
	node.set_meta(&"entry", entry)
	var at: Vector3 = LevelData.vec3(entry, "at")
	node.position = Vector3(at.x, _floor(world, entry, at), at.z)
	world.add_child(node)
	world.pickups[node.item_id] = node


func _zone(world: LevelWorld, entry: Dictionary) -> void:
	var zone: TriggerZone = TriggerZone.new()
	zone.zone_id = StringName(LevelData.text(entry, "id"))
	zone.name = String(zone.zone_id)
	zone.actions = entry
	zone.size = LevelData.vec3(entry, "size", Vector3(4, 3, 4))
	if zone.size.y == 0.0:
		zone.size.y = 3.0
	var at: Vector3 = LevelData.vec3(entry, "at")
	zone.position = Vector3(at.x, _floor(world, entry, at) - 0.5, at.z)
	world.add_child(zone)
	world.zones.append(zone)
