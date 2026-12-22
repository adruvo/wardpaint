class_name OrnamentLayout
extends RefCounted
## The layout grammar of docs/art-bible.md, "The ornament system": decides where white
## figures go on one wall of a log house, deterministic from the house seed. Corners get
## vertical bands, a third of the log joints get dotted lines on fully painted houses, the
## panels between openings get one large motif, openings get a border band and two small
## motifs at their top corners, gables a rosette or a tree.

enum Density { SPARSE, MEDIUM, FULL }

const MAX_PLACEMENTS: int = 24
const CORNER_BANDS: Array[StringName] = [&"teeth", &"zigzag", &"double_zigzag"]
const JOINT_BAND: StringName = &"dots"
const FRAME_BANDS: Array[StringName] = [&"zigzag", &"diamond_chain", &"teeth"]
const PANEL_MOTIFS: Array[StringName] = [
	&"sun_twelve", &"sun_dotted", &"star", &"heart", &"tree", &"knot"
]
const SMALL_MOTIFS: Array[StringName] = [&"rosette_small", &"diamond", &"cross", &"spiral"]
const GABLE_MOTIFS: Array[StringName] = [&"sun_twelve", &"tree", &"sun_dotted"]
const CORNER_WIDTH: float = 0.34
const LOG_STEP: float = 0.26


## A wall of length metres and height metres with openings (rects in wall metres).
static func wall(
	length: float, height: float, openings: Array[Rect2], density: Density, seed_value: int
) -> Array[OrnamentPlacement]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var result: Array[OrnamentPlacement] = []
	var corner: StringName = CORNER_BANDS[rng.randi() % CORNER_BANDS.size()]
	for u: float in [CORNER_WIDTH * 0.5 + 0.05, length - CORNER_WIDTH * 0.5 - 0.05]:
		var band: OrnamentPlacement = OrnamentPlacement.make(
			corner, Vector2(u, height * 0.5), Vector2(CORNER_WIDTH, height - 0.1), true
		)
		result.append(band)
	if density == Density.SPARSE:
		return result
	_frames(result, openings, rng, height)
	_panels(result, length, height, openings, rng, density)
	if density == Density.FULL:
		_joints(result, length, height, openings, rng)
	if result.size() > MAX_PLACEMENTS:
		result.resize(MAX_PLACEMENTS)
	return result


## The gable triangle above a wall: one figure in its widest part.
static func gable(width: float, rise: float, seed_value: int) -> Array[OrnamentPlacement]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var motif: StringName = GABLE_MOTIFS[rng.randi() % GABLE_MOTIFS.size()]
	var size: float = minf(width * 0.4, rise * 0.55)
	var result: Array[OrnamentPlacement] = []
	result.append(
		OrnamentPlacement.make(motif, Vector2(width * 0.5, rise * 0.36), Vector2(size, size))
	)
	return result


## Whether a placement keeps out of the openings and inside the wall.
static func fits(
	placement: OrnamentPlacement, length: float, height: float, openings: Array[Rect2]
) -> bool:
	var area: Rect2 = placement.rect()
	if area.position.x < -0.001 or area.end.x > length + 0.001:
		return false
	if area.position.y < -0.001 or area.end.y > height + 0.001:
		return false
	for opening: Rect2 in openings:
		if area.grow(-0.01).intersects(opening):
			return false
	return true


static func _frames(
	result: Array[OrnamentPlacement],
	openings: Array[Rect2],
	rng: RandomNumberGenerator,
	height: float
) -> void:
	var band: StringName = FRAME_BANDS[rng.randi() % FRAME_BANDS.size()]
	var small: StringName = SMALL_MOTIFS[rng.randi() % SMALL_MOTIFS.size()]
	for opening: Rect2 in openings:
		var top: float = opening.end.y + 0.12
		if top + 0.12 > height:
			continue
		var frame: OrnamentPlacement = OrnamentPlacement.make(
			band, Vector2(opening.get_center().x, top), Vector2(opening.size.x + 0.3, 0.2), true
		)
		result.append(frame)
		var lift: float = top + 0.32
		if lift + 0.14 > height:
			continue
		for side: float in [-1.0, 1.0]:
			var x: float = opening.get_center().x + side * (opening.size.x * 0.5 + 0.05)
			result.append(OrnamentPlacement.make(small, Vector2(x, lift), Vector2(0.28, 0.28)))


static func _panels(
	result: Array[OrnamentPlacement],
	length: float,
	height: float,
	openings: Array[Rect2],
	rng: RandomNumberGenerator,
	density: Density
) -> void:
	var edges: Array[float] = [CORNER_WIDTH + 0.1]
	var sorted: Array[Rect2] = openings.duplicate()
	sorted.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
	for opening: Rect2 in sorted:
		edges.append(opening.position.x - 0.25)
		edges.append(opening.end.x + 0.25)
	edges.append(length - CORNER_WIDTH - 0.1)
	var motif: StringName = PANEL_MOTIFS[rng.randi() % PANEL_MOTIFS.size()]
	var scale: float = 0.62 if density == Density.FULL else 0.5
	for index: int in range(0, edges.size(), 2):
		var start: float = edges[index]
		var end: float = edges[index + 1]
		var size: float = minf((end - start) * 0.85, height * scale)
		if size < 0.55:
			continue
		var placement: OrnamentPlacement = OrnamentPlacement.make(
			motif, Vector2((start + end) * 0.5, height * 0.52), Vector2(size, size)
		)
		if fits(placement, length, height, openings):
			result.append(placement)


static func _joints(
	result: Array[OrnamentPlacement],
	length: float,
	height: float,
	openings: Array[Rect2],
	rng: RandomNumberGenerator
) -> void:
	var rows: int = int(height / LOG_STEP)
	var wanted: int = maxi(1, rows / 3)
	var used: Array[int] = []
	var tries: int = 0
	while used.size() < wanted and tries < rows * 3:
		tries += 1
		var row: int = rng.randi_range(1, rows - 1)
		if used.has(row):
			continue
		var v: float = row * LOG_STEP
		var clear: bool = true
		for opening: Rect2 in openings:
			if v > opening.position.y - 0.15 and v < opening.end.y + 0.45:
				clear = false
		for placed: OrnamentPlacement in result:
			var area: Rect2 = placed.rect()
			var corner: bool = placed.band and placed.size.y > placed.size.x
			if not corner and v > area.position.y - 0.08 and v < area.end.y + 0.08:
				clear = false
		if not clear:
			continue
		used.append(row)
		var width: float = length - CORNER_WIDTH * 2.0 - 0.3
		result.append(
			OrnamentPlacement.make(JOINT_BAND, Vector2(length * 0.5, v), Vector2(width, 0.12), true)
		)
