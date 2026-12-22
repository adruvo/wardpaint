extends GdUnitTestSuite
## The ornament system (art bible "Ornament"): layouts keep out of doors and windows, the
## density changes how much is painted, and every house of level 1 gets its own pattern.

const LEVEL: String = "res://content/levels/last_lantern.json"


func test_sparse_walls_still_paint_corners_eave_and_frames() -> void:
	var window: Rect2 = Rect2(2.6, 1.0, 0.7, 0.62)
	var placements: Array[OrnamentPlacement] = OrnamentLayout.wall(
		6.0, 2.8, [window], OrnamentLayout.Density.SPARSE, 5
	)
	var style: OrnamentStyle = OrnamentStyle.pick(5)
	var corners: int = 0
	var framed: bool = false
	var eave: bool = false
	for placement: OrnamentPlacement in placements:
		assert_bool(placement.band).is_true()
		if placement.size.y > 2.0:
			corners += 1
			assert_str(String(placement.motif)).is_equal(String(style.corner))
		elif placement.center.y > 2.5:
			eave = true
		elif placement.center.y > window.end.y:
			framed = true
	assert_int(corners).is_equal(2)
	assert_bool(eave).is_true()
	assert_bool(framed).is_true()


func test_density_respects_the_grammar() -> void:
	for seed_value: int in 30:
		var sparse: Array[OrnamentPlacement] = OrnamentLayout.wall(
			7.0, 2.8, [], OrnamentLayout.Density.SPARSE, seed_value
		)
		for placement: OrnamentPlacement in sparse:
			assert_bool(placement.band).override_failure_message("sparse has no figures").is_true()
		var medium: Array[OrnamentPlacement] = OrnamentLayout.wall(
			7.0, 2.8, [], OrnamentLayout.Density.MEDIUM, seed_value
		)
		assert_int(_figures(medium)).is_greater_equal(1)
		var full: Array[OrnamentPlacement] = OrnamentLayout.wall(
			7.0, 2.8, [], OrnamentLayout.Density.FULL, seed_value
		)
		assert_float(_painted_area(full)).is_greater(_painted_area(medium))
		assert_float(_painted_area(medium)).is_greater(_painted_area(sparse))


func test_full_walls_are_nearly_covered() -> void:
	var door: Rect2 = Rect2(2.4, 0.0, 1.2, 2.05)
	var window: Rect2 = Rect2(4.6, 1.0, 0.7, 0.62)
	var openings: Array[Rect2] = [door, window]
	for seed_value: int in 10:
		var full: Array[OrnamentPlacement] = OrnamentLayout.wall(
			7.0, 2.8, openings, OrnamentLayout.Density.FULL, seed_value
		)
		var wall_area: float = 7.0 * 2.8 - door.get_area() - window.get_area()
		assert_float(_painted_area(full) / wall_area).is_greater(0.55)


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


func test_gable_figures_stay_inside_the_triangle() -> void:
	for seed_value: int in 12:
		for density: OrnamentLayout.Density in [
			OrnamentLayout.Density.SPARSE,
			OrnamentLayout.Density.MEDIUM,
			OrnamentLayout.Density.FULL
		]:
			for size: Vector2 in [Vector2(5.0, 1.95), Vector2(4.5, 1.76), Vector2(6.0, 2.34)]:
				var placements: Array[OrnamentPlacement] = OrnamentLayout.gable(
					size.x, size.y, density, seed_value
				)
				assert_int(placements.size()).is_greater_equal(3)
				for placement: OrnamentPlacement in placements:
					(
						assert_bool(OrnamentLayout.inside_gable(placement, size.x, size.y))
						. override_failure_message(
							"%s at %s leaves the gable" % [placement.motif, placement.center]
						)
						. is_true()
					)
	var figure: OrnamentPlacement = OrnamentLayout.gable(5.0, 1.95, 0, 4)[0]
	assert_float(figure.center.x).is_equal_approx(2.5, 0.001)
	assert_float(figure.size.x).is_greater(0.8)


func test_the_two_gables_of_a_house_differ() -> void:
	var style: OrnamentStyle = OrnamentStyle.pick(9)
	var front: OrnamentPlacement = OrnamentLayout.gable(5.0, 1.95, 1, 20, style)[0]
	var back: OrnamentPlacement = OrnamentLayout.gable(5.0, 1.95, 1, 21, style)[0]
	if style.gable != style.panels[0]:
		assert_str(String(front.motif)).is_not_equal(String(back.motif))


func test_styles_differ_between_houses() -> void:
	var seen: Dictionary[String, bool] = {}
	for seed_value: int in 40:
		var style: OrnamentStyle = OrnamentStyle.pick(seed_value)
		var key: String = "%s %s %s %s" % [style.corner, style.frame, style.registers, style.panels]
		seen[key] = true
		assert_str(String(style.registers[0])).is_not_equal(String(style.registers[1]))
		assert_str(String(style.panels[0])).is_not_equal(String(style.panels[1]))
	assert_int(seen.size()).is_greater(30)


func test_placements_turn_with_their_rotation() -> void:
	var rake: OrnamentPlacement = OrnamentPlacement.make(
		&"zigzag", Vector2(1.0, 1.0), Vector2(2.0, 0.2), true, PI * 0.5
	)
	var area: Rect2 = rake.bounds()
	assert_float(area.size.x).is_equal_approx(0.2, 0.001)
	assert_float(area.size.y).is_equal_approx(2.0, 0.001)
	var spans: Array[Vector2] = OrnamentLayout.free_spans(0.0, 6.0, 0.0, 1.0, [Rect2(2, 0, 1, 2)])
	assert_int(spans.size()).is_equal(2)
	assert_float(spans[0].y).is_less(2.0)
	assert_float(spans[1].x).is_greater(3.0)


func _figures(placements: Array[OrnamentPlacement]) -> int:
	var count: int = 0
	for placement: OrnamentPlacement in placements:
		if not placement.band:
			count += 1
	return count


## Area of the wall inside painted figures and bands (the bounding boxes, so a measure of
## how much of the wall the grammar claims, not of the ink).
func _painted_area(placements: Array[OrnamentPlacement]) -> float:
	var area: float = 0.0
	for placement: OrnamentPlacement in placements:
		area += placement.size.x * placement.size.y
	return area


func test_every_motif_the_layouts_use_is_in_the_atlas() -> void:
	var cells: Dictionary[StringName, int] = OrnamentLibrary.cells()
	var used: Array[StringName] = OrnamentStyle.all_ids()
	for motif: StringName in used:
		assert_bool(cells.has(motif)).override_failure_message("%s missing" % motif).is_true()
	var bands: Array[StringName] = OrnamentLibrary.ids_of_kind("band")
	for band: StringName in OrnamentStyle.REGISTER_BANDS + OrnamentStyle.CORNER_BANDS:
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
		OrnamentLayout.gable(5.0, 2.0, OrnamentLayout.Density.FULL, 2),
	]
	var texture: ImageTexture = OrnamentTexture.build(walls, OrnamentLibrary.cells())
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


func test_the_placement_texture_is_sorted_by_left_edge() -> void:
	var walls: Array = [OrnamentLayout.wall(7.0, 2.8, [], OrnamentLayout.Density.FULL, 3)]
	var image: Image = OrnamentTexture.build(walls, OrnamentLibrary.cells()).get_image()
	var last: float = -INF
	for index: int in OrnamentLayout.MAX_PLACEMENTS:
		if image.get_pixel(index * 2, 0).b <= 0.0:
			break
		var left: float = image.get_pixel(index * 2 + 1, 0).a
		assert_float(left).is_greater_equal(last)
		last = left
