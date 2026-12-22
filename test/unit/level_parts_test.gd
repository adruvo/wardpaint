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
	assert_float(terrain.height_at(-44.0, 0.0)).is_greater(near_shed + 1.0)
	var body: StaticBody3D = auto_free(terrain.build_body())
	assert_int(body.get_child_count()).is_greater(0)
	var mesh: MeshInstance3D = auto_free(terrain.build_mesh())
	assert_object(mesh.mesh).is_not_null()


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
