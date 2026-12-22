class_name OrnamentTexture
extends RefCounted
## Packs the placements of a house's walls into the small data texture the log wall shader
## reads: one row per wall, two pixels per placement (see assets/shaders/log_wall.gdshader).


static func build(
	walls: Array, cells: Dictionary[StringName, int], seed_value: int
) -> ImageTexture:
	var width: int = OrnamentLayout.MAX_PLACEMENTS * 2
	var image: Image = Image.create_empty(width, maxi(walls.size(), 1), false, Image.FORMAT_RGBAF)
	image.fill(Color(0, 0, 0, 0))
	for row: int in walls.size():
		var placements: Array = walls[row]
		for index: int in mini(placements.size(), OrnamentLayout.MAX_PLACEMENTS):
			var placement: OrnamentPlacement = placements[index]
			if not cells.has(placement.motif):
				push_error("Motif %s is not in the ornament atlas" % placement.motif)
				continue
			var p: OrnamentPlacement = placement
			image.set_pixel(index * 2, row, Color(p.center.x, p.center.y, p.size.x, p.size.y))
			var info: Color = Color(
				float(cells[p.motif]), p.rotation, 1.0 if p.band else 0.0, float(seed_value % 97)
			)
			image.set_pixel(index * 2 + 1, row, info)
	return ImageTexture.create_from_image(image)
