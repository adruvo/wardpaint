extends GdUnitTestSuite
## Level builders: mesh pieces, wall collision blocks, terrain heights, props and pickups.

const LEVEL: String = "res://content/levels/last_lantern.json"


func test_a_log_piece_is_a_closed_mesh_with_uvs() -> void:
	var st: SurfaceTool = MeshKit.begin()
	MeshKit.log_piece(st, Vector3.ZERO, Vector3(3, 0, 0), 0.15, 0.0, 0.0, 0, Vector3.UP)
	var mesh: ArrayMesh = MeshKit.finish(st, Materials.wood())
	assert_int(mesh.get_surface_count()).is_equal(1)
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	assert_int(vertices.size()).is_greater(30)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	assert_int(uvs.size()).is_equal(vertices.size())


func test_a_vertical_log_piece_is_built_too() -> void:
	var st: SurfaceTool = MeshKit.begin()
	MeshKit.log_piece(st, Vector3.ZERO, Vector3(0, 2, 0), 0.1, 0.0, 0.0, 0, Vector3.UP)
	assert_int(MeshKit.finish(st, Materials.wood()).get_surface_count()).is_equal(1)


func test_finishing_an_empty_mesh_gives_an_empty_mesh() -> void:
	assert_int(MeshKit.finish(MeshKit.begin(), Materials.wood()).get_surface_count()).is_equal(0)


func test_wall_blocks_cover_the_wall_except_the_door() -> void:
	var door: Rect2 = Rect2(2.0, 0.0, 1.0, 2.0)
	var blocks: Array[Rect2] = WallBlocks.solid(5.0, 2.8, [door])
	var area: float = 0.0
	for block: Rect2 in blocks:
		assert_bool(block.intersects(door.grow(-0.01))).is_false()
		area += block.get_area()
	assert_float(area).is_equal_approx(5.0 * 2.8 - door.get_area(), 0.001)


func test_wall_corners_follow_the_house_outline() -> void:
	for wall: int in 4:
		var frame: Array[Vector3] = LogHouseBuilder.wall_frame(wall, 6.0, 5.0)
		var corner: Vector3 = frame[0]
		var along: Vector3 = frame[1]
		var outward: Vector3 = frame[2]
		assert_float(along.dot(outward)).is_equal_approx(0.0, 0.0001)
		assert_float(absf(corner.x)).is_equal_approx(3.0, 0.0001)
		assert_float(absf(corner.z)).is_equal_approx(2.5, 0.0001)
		var middle: Vector3 = corner + along * (6.0 if wall % 2 == 0 else 5.0) * 0.5
		assert_float((middle + outward).length()).is_greater(middle.length())


func test_terrain_is_flat_under_houses_and_low_in_the_stream() -> void:
	var data: LevelData = LevelData.load_file(LEVEL)
	var terrain: Terrain = Terrain.from_layout(data.section("terrain"))
	var near_shed: float = terrain.height_at(0.0, 64.0)
	assert_float(absf(near_shed - terrain.height_at(1.0, 64.5))).is_less(0.05)
	assert_float(terrain.height_at(10.0, -8.6)).is_less(near_shed - 0.3)
	assert_float(terrain.height_at(-59.0, 0.0)).is_greater(near_shed + 1.0)
	var body: StaticBody3D = auto_free(terrain.build_body())
	assert_int(body.get_child_count()).is_greater(0)
	var mesh: MeshInstance3D = auto_free(terrain.build_mesh())
	assert_object(mesh.mesh).is_not_null()


## The layout is edited by hand (content/levels/README.md): a house moved or added without
## its flat would stand on a slope with a gap under one wall. Every footprint must be level.
func test_every_house_stands_on_level_ground() -> void:
	var data: LevelData = LevelData.load_file(LEVEL)
	var terrain: Terrain = Terrain.from_layout(data.section("terrain"))
	for house: Dictionary in data.items("houses"):
		var at: Vector3 = LevelData.vec3(house, "at")
		var size: Vector3 = LevelData.vec3(house, "size", Vector3(6.0, 0.0, 5.0))
		var turn: float = deg_to_rad(LevelData.num(house, "yaw", 0.0))
		var low: float = INF
		var high: float = -INF
		for corner: Vector3 in [
			Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3.ZERO
		]:
			var spot: Vector3 = at + (corner * size * 0.5).rotated(Vector3.UP, turn)
			var height: float = terrain.height_at(spot.x, spot.z)
			low = minf(low, height)
			high = maxf(high, height)
		(
			assert_float(high - low)
			. override_failure_message(
				"house %s stands on a slope of %.2f m" % [house.get("id", "?"), high - low]
			)
			. is_less(0.12)
		)


func test_fences_props_forests_and_pickups_build_with_collision() -> void:
	var data: LevelData = LevelData.load_file(LEVEL)
	var terrain: Terrain = Terrain.from_layout(data.section("terrain"))
	var props: PropBuilder = PropBuilder.new(terrain)
	var fence: Node3D = auto_free(props.fence(data.items("fences")[0]))
	assert_int(fence.find_children("*", "CollisionShape3D", true, false).size()).is_greater(0)
	var forest: Node3D = auto_free(props.forest(data.items("forests")[0]))
	assert_int(forest.find_children("*", "MultiMeshInstance3D", true, false).size()).is_greater(0)
	var village: VillageProps = VillageProps.new(terrain)
	for entry: Dictionary in data.items("props"):
		var prop: Node3D = auto_free(village.build(entry))
		assert_object(prop).override_failure_message(LevelData.text(entry, "kind")).is_not_null()
	assert_int(FirMesh.build().get_surface_count()).is_greater(0)
	for pickup: PickupDef in ContentLibrary.pickups().values():
		var visual: Node3D = auto_free(PickupVisual.make(pickup))
		assert_int(visual.get_child_count()).override_failure_message(String(pickup.id)).is_greater(
			0
		)


func test_a_lantern_flickers_around_its_energy() -> void:
	var lantern: Lantern = auto_free(Lantern.new())
	lantern.energy = 2.0
	add_child(lantern)
	var light: OmniLight3D = lantern.find_children("*", "OmniLight3D", true, false)[0]
	for frame: int in 30:
		await get_tree().process_frame
		assert_float(light.light_energy).is_between(1.0, 3.0)


func test_node_find_reaches_a_nested_animation_player() -> void:
	var root: Node3D = auto_free(Node3D.new())
	var middle: Node3D = Node3D.new()
	root.add_child(middle)
	var player: AnimationPlayer = AnimationPlayer.new()
	middle.add_child(player)
	assert_object(NodeFind.animation_player(root)).is_same(player)
	var empty: Node3D = auto_free(Node3D.new())
	assert_object(NodeFind.animation_player(empty)).is_null()


func test_matter_kinds_cover_what_the_level_is_made_of() -> void:
	for kind: Matter.Kind in [Matter.Kind.SNOW, Matter.Kind.WOOD, Matter.Kind.STRAW]:
		assert_int(kind).is_not_equal(Matter.Kind.NONE)


func test_the_level_builder_assembles_every_part_of_level_one() -> void:
	var data: LevelData = LevelData.load_file(LEVEL)
	var world: LevelWorld = auto_free(LevelBuilder.new().build(data))
	assert_int(world.pickups.size()).is_equal(data.items("pickups").size())
	assert_int(world.zones.size()).is_equal(data.items("zones").size())
	assert_int(world.spawns.size()).is_equal(data.items("spawns").size())
	assert_object(world.terrain).is_not_null()
	assert_int(world.find_children("*", "Lantern", true, false).size()).is_equal(
		data.items("lanterns").size()
	)


func test_hills_and_drifts_raise_the_snow_only_within_their_reach() -> void:
	var flat: Dictionary = {"origin": [0, 0], "size": [40, 40], "edge": 0.0}
	var plain: Terrain = Terrain.from_layout(flat)
	var shaped: Dictionary = flat.duplicate()
	shaped["hills"] = [{"at": [20, 20], "radius": 8.0, "height": 3.0}]
	shaped["drifts"] = [{"from": [4, 5], "to": [14, 5], "width": 2.0, "height": 0.6}]
	var terrain: Terrain = Terrain.from_layout(shaped)
	var top: float = terrain.height_at(20.0, 20.0) - plain.height_at(20.0, 20.0)
	assert_float(top).is_equal_approx(3.0, 0.05)
	assert_float(terrain.height_at(20.0, 30.0)).is_equal_approx(plain.height_at(20.0, 30.0), 0.001)
	assert_float(terrain.height_at(9.0, 5.0) - plain.height_at(9.0, 5.0)).is_greater(0.4)
	assert_float(terrain.height_at(9.0, 9.0)).is_equal_approx(plain.height_at(9.0, 9.0), 0.001)


func test_streams_carve_beds_that_the_builder_covers_with_ice() -> void:
	var layout: Dictionary = {
		"origin": [0, 0],
		"size": [30, 30],
		"edge": 0.0,
		"streams": [{"points": [[6, 15], [24, 15]], "width": 4.0, "depth": 0.8, "ice": -0.5}],
	}
	var terrain: Terrain = Terrain.from_layout(layout)
	assert_int(terrain.streams.size()).is_equal(1)
	assert_float(terrain.height_at(10.0, 15.0)).is_equal_approx(-0.8, 0.05)
	var bed: Terrain.StreamBed = terrain.streams[0]
	assert_float(terrain.surface_at(10.0, 15.0)).is_equal_approx(bed.ice, 0.001)
	assert_float(terrain.surface_at(10.0, 2.0)).is_equal(terrain.height_at(10.0, 2.0))
	var ice: Node3D = auto_free(PropBuilder.new(terrain).ice(bed.points, bed.width, bed.ice))
	var shapes: Array[Node] = ice.find_children("*", "CollisionShape3D", true, false)
	assert_int(shapes.size()).is_equal(1)
	assert_int(ice.find_children("*", "MeshInstance3D", true, false).size()).is_equal(1)
	# Wherever the carved bank dips below the ice, also round the ends, the ice holds a body up.
	var shape: CollisionShape3D = shapes[0]
	var box: BoxShape3D = shape.shape as BoxShape3D
	for x: int in range(0, 31):
		for z: int in range(5, 26):
			if terrain.height_at(x, z) >= bed.ice:
				continue
			var local: Vector3 = shape.transform.affine_inverse() * Vector3(x, bed.ice, z)
			var inside: bool = (
				absf(local.x) <= box.size.x * 0.5 and absf(local.z) <= box.size.z * 0.5
			)
			assert_bool(inside).override_failure_message("hole at %d, %d" % [x, z]).is_true()


func test_footprint_trails_lay_prints_along_their_line() -> void:
	var terrain: Terrain = Terrain.from_layout({"origin": [0, 0], "size": [20, 20], "edge": 0.0})
	for kind: String in FootprintTrail.KINDS:
		var entry: Dictionary = {"id": kind, "kind": kind, "points": [[2, 2], [12, 2]], "seed": 3}
		var trail: MeshInstance3D = auto_free(FootprintTrail.build(entry, terrain))
		var trail_mesh: ArrayMesh = trail.mesh as ArrayMesh
		var vertices: int = trail_mesh.surface_get_array_len(0)
		var stride: float = FootprintTrail.KINDS[kind][0]
		assert_float(vertices / 6.0).override_failure_message(kind).is_between(
			10.0 / stride * 0.8, 10.0 / stride * 1.3
		)
		var image: Image = FootprintTrail.texture(kind).get_image()
		var strongest: float = 0.0
		for y: int in range(0, image.get_height(), 4):
			for x: int in range(0, image.get_width(), 4):
				strongest = maxf(strongest, image.get_pixel(x, y).a)
		assert_float(strongest).override_failure_message(kind).is_greater(0.5)
		assert_float(image.get_pixel(1, 1).a).is_less(0.05)


func test_every_prop_kind_builds_meshes_and_the_mill_wheel_turns() -> void:
	var terrain: Terrain = Terrain.from_layout({"origin": [0, 0], "size": [20, 20], "edge": 0.0})
	var village: VillageProps = VillageProps.new(terrain)
	var kinds: Array[String] = [
		"woodpile",
		"stump",
		"well",
		"cross",
		"beehive",
		"barrel",
		"bench",
		"bridge",
		"shelter",
		"threshold",
		"haystack",
		"logs",
		"branches",
		"chips",
		"signpost",
		"tree",
		"sledge",
		"trough",
		"mill_wheel",
		"effigy",
		"millstone",
		"workbench",
		"shelf",
		"table",
		"bed",
		"sack",
		"bucket",
		"crate",
		"stove",
		"tools",
		"ladder",
		"straw_heap",
		"planks"
	]
	for kind: String in kinds:
		var prop: Node3D = auto_free(village.build({"kind": kind, "at": [5, 5], "seed": 2}))
		var meshes: int = prop.find_children("*", "MeshInstance3D", true, false).size()
		assert_int(meshes).override_failure_message(kind).is_greater(0)
	var wheel: Node3D = auto_free(village.build({"kind": "mill_wheel", "at": [5, 5]}))
	var spinner: Spinner = wheel.find_children("*", "Spinner", true, false)[0]
	add_child(wheel)
	var before: Basis = spinner.basis
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(spinner.basis.is_equal_approx(before)).is_false()
	assert_bool(FarmProps.add("no_such_kind", {}, PropParts.new())).is_false()
	assert_bool(FieldProps.add("no_such_kind", {}, PropParts.new())).is_false()
	assert_bool(InteriorProps.add("no_such_kind", {}, PropParts.new())).is_false()


func test_a_signpost_has_a_board_per_arrow_and_roofs_wear_a_snow_cornice() -> void:
	var one: PropParts = PropParts.new()
	assert_bool(FieldProps.add("signpost", {"arrows": [0]}, one)).is_true()
	var three: PropParts = PropParts.new()
	assert_bool(FieldProps.add("signpost", {"arrows": [0, 90, 180]}, three)).is_true()
	assert_int(_vertices(three, &"wood_plain")).is_greater(_vertices(one, &"wood_plain"))
	assert_int(_vertices(three, &"iron")).is_equal(_vertices(one, &"iron") * 3)
	var direct: PropParts = PropParts.new()
	SignpostMesh.build(direct, {})
	assert_vector(direct.size).is_equal(Vector3(0.3, SignpostMesh.HEIGHT, 0.3))
	for mesh: MeshInstance3D in direct.meshes():
		mesh.free()
	var house: Node3D = auto_free(
		LogHouseBuilder.new().build({"id": "h", "at": [0, 0], "size": [6, 5]}, 0.0)
	)
	var roof: Node = house.find_child("Roof", false, false)
	assert_object(roof.find_child("RoofSnow", false, false)).is_not_null()
	assert_object(roof.find_child("Icicles", true, false)).is_not_null()


static func _vertices(parts: PropParts, material: StringName) -> int:
	var total: int = 0
	for mesh: MeshInstance3D in parts.meshes():
		if mesh.name == String(material):
			total = (mesh.mesh as ArrayMesh).surface_get_array_len(0)
		mesh.free()
	return total


func test_prop_parts_keep_one_surface_per_material_and_turn_profiles() -> void:
	var parts: PropParts = PropParts.new()
	PropParts.lathe(
		parts.tool(&"straw"), Vector3.ZERO, [Vector2(1, 0), Vector2(0.5, 1), Vector2(0, 1.2)], 8
	)
	MeshKit.box(parts.tool(&"wood"), Transform3D.IDENTITY, Vector3.ONE)
	parts.tool(&"iron")
	var meshes: Array[MeshInstance3D] = parts.meshes()
	assert_int(meshes.size()).is_equal(2)
	for mesh: MeshInstance3D in meshes:
		auto_free(mesh)
	var straw: ArrayMesh = meshes[0].mesh as ArrayMesh
	assert_int(straw.surface_get_array_len(0)).is_equal(8 * 2 * 6)
	parts.solid(Vector3.ONE, Vector3.UP)
	assert_int(parts.bodies.size()).is_equal(1)
	auto_free(parts.bodies[0])
	assert_object(PropParts.material(&"straw")).is_instanceof(ShaderMaterial)


func test_the_level_builds_gates_lights_and_trails_from_its_layout() -> void:
	var data: LevelData = LevelData.load_file(LEVEL)
	var world: LevelWorld = auto_free(LevelBuilder.new().build(data))
	for gate: Dictionary in data.items("gates"):
		var door: DoorNode = world.doors[StringName(LevelData.text(gate, "id"))]
		assert_str(String(door.key)).is_equal(LevelData.text(gate, "key"))
	var lights: int = 0
	for entry: Dictionary in data.items("lights"):
		lights += world.find_children(LevelData.text(entry, "id"), "Light3D", true, false).size()
	assert_int(lights).is_equal(data.items("lights").size())
	for entry: Dictionary in data.items("trails"):
		var found: Array[Node] = world.find_children(LevelData.text(entry, "id"), "", true, false)
		assert_int(found.size()).override_failure_message(LevelData.text(entry, "id")).is_equal(1)


func test_lantern_glass_and_cage_face_outward() -> void:
	for st: SurfaceTool in [LanternMesh.glass(), LanternMesh.cage()]:
		var mesh: ArrayMesh = MeshKit.finish(st, Materials.plain(&"iron"))
		var arrays: Array = mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		assert_int(vertices.size() % 3).is_equal(0)
		for start: int in range(0, vertices.size(), 3):
			var a: Vector3 = vertices[start]
			var turn: Vector3 = (vertices[start + 1] - a).cross(vertices[start + 2] - a)
			if turn.length() < 0.000001:
				continue
			# Godot draws clockwise triangles as front faces: seen from the normal's side.
			assert_float(turn.dot(normals[start])).is_less_equal(0.0)


func test_lantern_glass_sits_inside_the_bars() -> void:
	assert_float(LanternMesh.RADIUS_TOP).is_greater(LanternMesh.RADIUS_BOTTOM)
	assert_float(Lantern.FLAME.y).is_between(LanternMesh.GLASS_BOTTOM, LanternMesh.GLASS_TOP)
	assert_float(LanternMesh.FOOT).is_less(LanternMesh.GLASS_BOTTOM)


func test_the_menu_backdrop_builds_its_village_and_creature() -> void:
	var data: LevelData = LevelData.load_file(MenuScenery.BACKDROP)
	assert_object(data).is_not_null()
	var world: LevelWorld = auto_free(LevelBuilder.new().build(data))
	assert_int(world.find_children("*", "Lantern", true, false).size()).is_greater_equal(2)
	var creature: Dictionary = data.section("creature")
	assert_bool(ResourceLoader.exists(LevelData.text(creature, "scene"))).is_true()
	var camera: Dictionary = data.section("camera")
	assert_float(LevelData.num(camera, "fov", 0.0)).is_between(30.0, 70.0)
