extends GdUnitTestSuite
## The ornament system (art bible "Ornament"): layouts keep out of doors and windows, the
## density changes how much is painted, and every house of level 1 gets its own pattern.

const LEVEL: String = "res://content/levels/last_lantern.json"


func test_sparse_walls_get_only_the_corner_bands() -> void:
	var placements: Array[OrnamentPlacement] = OrnamentLayout.wall(
		6.0, 2.8, [], OrnamentLayout.Density.SPARSE, 5
	)
	assert_int(placements.size()).is_equal(2)
	for placement: OrnamentPlacement in placements:
		assert_bool(placement.band).is_true()
		assert_bool(OrnamentLayout.CORNER_BANDS.has(placement.motif)).is_true()


func test_every_placement_fits_the_wall_and_avoids_the_openings() -> void:
	var door: Rect2 = Rect2(2.4, 0.0, 1.2, 2.05)
	var window: Rect2 = Rect2(4.6, 1.0, 0.7, 0.62)
	var openings: Array[Rect2] = [door, window]
	for seed_value: int in 40:
		for density: OrnamentLayout.Density in [
			OrnamentLayout.Density.MEDIUM, OrnamentLayout.Density.FULL
		]:
			var placements: Array[OrnamentPlacement] = OrnamentLayout.wall(
				7.0, 2.8, openings, density, seed_value
			)
			assert_int(placements.size()).is_less_equal(OrnamentLayout.MAX_PLACEMENTS)
			for placement: OrnamentPlacement in placements:
				var fits: bool = OrnamentLayout.fits(placement, 7.0, 2.8, openings)
				(
					assert_bool(fits)
					. override_failure_message(
						(
							"%s at %s does not fit (seed %d)"
							% [placement.motif, placement.center, seed_value]
						)
					)
					. is_true()
				)


func test_full_density_paints_more_than_medium() -> void:
	var medium: int = 0
	var full: int = 0
	for seed_value: int in 20:
		medium += (
			OrnamentLayout.wall(7.0, 2.8, [], OrnamentLayout.Density.MEDIUM, seed_value).size()
		)
		full += OrnamentLayout.wall(7.0, 2.8, [], OrnamentLayout.Density.FULL, seed_value).size()
	assert_int(full).is_greater(medium)


func test_the_gable_figure_sits_inside_the_triangle() -> void:
	var placements: Array[OrnamentPlacement] = OrnamentLayout.gable(5.0, 1.95, 3)
	assert_int(placements.size()).is_equal(1)
	var area: Rect2 = placements[0].rect()
	assert_bool(OrnamentLayout.GABLE_MOTIFS.has(placements[0].motif)).is_true()
	assert_float(area.position.y).is_greater_equal(0.0)
	assert_float(area.end.y).is_less(1.95)
	assert_float(area.get_center().x).is_equal_approx(2.5, 0.001)


func test_every_motif_the_layouts_use_is_in_the_atlas() -> void:
	var cells: Dictionary[StringName, int] = OrnamentLibrary.cells()
	var used: Array[StringName] = []
	used.append_array(OrnamentLayout.CORNER_BANDS)
	used.append_array(OrnamentLayout.FRAME_BANDS)
	used.append_array(OrnamentLayout.PANEL_MOTIFS)
	used.append_array(OrnamentLayout.SMALL_MOTIFS)
	used.append_array(OrnamentLayout.GABLE_MOTIFS)
	used.append(OrnamentLayout.JOINT_BAND)
	for motif: StringName in used:
		assert_bool(cells.has(motif)).override_failure_message("%s missing" % motif).is_true()
	var bands: Array[StringName] = OrnamentLibrary.ids_of_kind("band")
	for band: StringName in OrnamentLayout.CORNER_BANDS:
		assert_bool(bands.has(band)).is_true()
	var motifs: Array[StringName] = OrnamentLibrary.ids_of_kind("motif")
	assert_bool(motifs.has(&"sun_twelve")).is_true()
	(
		assert_bool(motifs.has(&"sun"))
		. override_failure_message("the ward's own sun is not decor")
		. is_false()
	)


func test_the_placement_texture_has_two_pixels_per_placement_and_a_row_per_wall() -> void:
	var walls: Array = [
		OrnamentLayout.wall(6.0, 2.8, [], OrnamentLayout.Density.FULL, 1),
		OrnamentLayout.gable(5.0, 2.0, 2),
	]
	var texture: ImageTexture = OrnamentTexture.build(walls, OrnamentLibrary.cells(), 1)
	assert_int(texture.get_height()).is_greater_equal(walls.size())
	assert_int(texture.get_width()).is_greater_equal(OrnamentLayout.MAX_PLACEMENTS * 2)


func test_every_house_of_level_one_is_painted_differently() -> void:
	var data: LevelData = LevelData.load_file(LEVEL)
	var builder: LogHouseBuilder = LogHouseBuilder.new()
	var patterns: Dictionary[String, String] = {}
	for entry: Dictionary in data.items("houses"):
		var house: Node3D = auto_free(builder.build(entry, 0.0))
		var walls: MeshInstance3D = house.get_node("Walls")
		var material: ShaderMaterial = walls.mesh.surface_get_material(0)
		var texture: ImageTexture = material.get_shader_parameter(&"placements")
		var hash_text: String = str(hash(texture.get_image().get_data()))
		(
			assert_bool(patterns.has(hash_text))
			. override_failure_message(
				"%s looks like %s" % [entry.get("id"), patterns.get(hash_text, "")]
			)
			. is_false()
		)
		patterns[hash_text] = LevelData.text(entry, "id")
	assert_int(patterns.size()).is_equal(data.items("houses").size())
