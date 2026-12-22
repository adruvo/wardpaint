class_name OrnamentLayout
extends RefCounted
## The layout grammar of docs/art-bible.md, "The ornament system": decides where white
## figures go on one wall of a log house, deterministic from the house seed and style.
##
## Every density: vertical corner bands, teeth under the eave, a band over every opening.
## Medium adds frame sides and sills, a crest over each opening, a plinth band, one large
## figure per panel between openings and a few dotted joints. Full adds wider corners,
## small figures at the frame corners and registers (rows of small figures between
## dotted lines) over what is left of the wall, so the timber shows only in narrow gaps.

enum Density { SPARSE, MEDIUM, FULL }

const MAX_PLACEMENTS: int = 48
const CORNER_WIDTH: float = 0.3
const EDGE: float = 0.04
const EAVE_HEIGHT: float = 0.2
## The eave band sits this far under the wall top, where the roof edge does not hide it.
const EAVE_DROP: float = 0.14
## Full walls give a large figure only to panels at least this wide; narrower ones get
## registers, so the paint stays dense between close windows.
const WIDE_PANEL: float = 1.7
const PLINTH_HEIGHT: float = 0.22
const FRAME_BAND: float = 0.16
## Room left for the window trim (posts, lintel, sill) between an opening and its band.
const FRAME_GAP: float = 0.1
const CREST: float = 0.3
const REGISTER: float = 0.4
const JOINT: float = 0.12
const LOG_STEP: float = 0.26
## Gaps of bare timber between figures, so the logs still read.
const SPACING: float = 0.06


## A wall of length metres and height metres with openings (rects in wall metres).
static func wall(
	length: float,
	height: float,
	openings: Array[Rect2],
	density: Density,
	seed_value: int,
	style: OrnamentStyle = null
) -> Array[OrnamentPlacement]:
	if style == null:
		style = OrnamentStyle.pick(seed_value)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(seed_value)
	var result: Array[OrnamentPlacement] = []
	var corner: float = CORNER_WIDTH + (0.08 if density == Density.FULL else 0.0)
	for u: float in [corner * 0.5 + EDGE, length - corner * 0.5 - EDGE]:
		result.append(
			OrnamentPlacement.make(
				style.corner, Vector2(u, height * 0.5), Vector2(corner, height - EDGE * 3.0), true
			)
		)
	var left: float = corner + EDGE + SPACING
	var right: float = length - corner - EDGE - SPACING
	var blockers: Array[Rect2] = []
	for opening: Rect2 in openings:
		blockers.append(_frame(result, opening, height, density, style))
	var eave_y: float = height - EAVE_DROP - EAVE_HEIGHT * 0.5
	_band_row(result, style.eave, left, right, eave_y, EAVE_HEIGHT, blockers, PI)
	if density == Density.SPARSE:
		return _capped(result)
	var plinth_y: float = PLINTH_HEIGHT * 0.5 + EDGE
	_band_row(result, style.plinth, left, right, plinth_y, PLINTH_HEIGHT, blockers, 0.0)
	var low: float = PLINTH_HEIGHT + EDGE + SPACING * 2.0
	var high: float = height - EAVE_DROP - EAVE_HEIGHT - SPACING * 2.0
	_panels(result, left, right, low, high, blockers, density, style)
	if density == Density.FULL:
		_registers(result, left, right, low, high, blockers, style)
	else:
		_joints(result, left, right, low, high, blockers, rng)
	return _capped(result)


## The gable triangle above a wall (base width, rise): a large figure in its widest part
## (the style's gable figure for even seeds, its panel figure for odd ones),
## bands along both rakes; medium adds a band along the base, full two small figures.
static func gable(
	width: float, rise: float, density: Density, seed_value: int, style: OrnamentStyle = null
) -> Array[OrnamentPlacement]:
	if style == null:
		style = OrnamentStyle.pick(seed_value)
	var result: Array[OrnamentPlacement] = []
	var center_y: float = rise * 0.36
	var room: float = width * (1.0 - center_y / rise) / (1.0 + width / (2.0 * rise))
	# Smaller than the room so the rake bands keep clear of the figure.
	var size: float = minf(room * 0.74, center_y * 2.0 - 0.1)
	# The two gables of a house carry different figures of the same painter.
	var motif: StringName = style.gable if seed_value % 2 == 0 else style.panels[0]
	var figure: OrnamentPlacement = OrnamentPlacement.make(
		motif, Vector2(width * 0.5, center_y), Vector2(size, size)
	)
	result.append(figure)
	var slope: float = sqrt(width * width * 0.25 + rise * rise)
	var angle: float = atan2(rise, width * 0.5)
	var inset: float = FRAME_BAND * 0.5 + 0.08
	for side: float in [-1.0, 1.0]:
		var along: Vector2 = Vector2(width * 0.5, rise).normalized()
		var inward: Vector2 = Vector2(along.y, -along.x)
		var middle: Vector2 = Vector2(width * 0.25, rise * 0.5) + inward * inset
		if side > 0.0:
			middle.x = width - middle.x
		result.append(
			OrnamentPlacement.make(
				style.rake,
				middle,
				Vector2(_tiled(slope * 0.62, FRAME_BAND, true), FRAME_BAND),
				true,
				angle * -side
			)
		)
	if density == Density.SPARSE:
		return result
	var base_y: float = FRAME_BAND * 0.5 + 0.06
	var blockers: Array[Rect2] = [figure.bounds()]
	_band_row(result, style.frame, width * 0.19, width * 0.81, base_y, FRAME_BAND, blockers, 0.0)
	if density == Density.FULL:
		var small: float = minf(rise * 0.2, 0.34)
		for side: float in [-1.0, 1.0]:
			var at: Vector2 = Vector2(width * (0.5 + side * 0.26), FRAME_BAND + 0.12 + small * 0.5)
			result.append(OrnamentPlacement.make(style.small, at, Vector2(small, small)))
	return result


## Whether every corner of a placement lies inside the gable triangle.
static func inside_gable(placement: OrnamentPlacement, width: float, rise: float) -> bool:
	for point: Vector2 in placement.corners():
		if point.y < -0.001:
			return false
		var half: float = width * 0.5 * (1.0 - point.y / rise)
		if absf(point.x - width * 0.5) > half + 0.001:
			return false
	return true


## Whether a placement keeps out of the openings and inside the wall.
static func fits(
	placement: OrnamentPlacement, length: float, height: float, openings: Array[Rect2]
) -> bool:
	var area: Rect2 = placement.bounds()
	if area.position.x < -0.001 or area.end.x > length + 0.001:
		return false
	if area.position.y < -0.001 or area.end.y > height + 0.001:
		return false
	for opening: Rect2 in openings:
		if area.grow(-0.01).intersects(opening):
			return false
	return true


## Free stretches of [from, to] along u at heights [low, high], outside the blockers.
static func free_spans(
	from: float, to: float, low: float, high: float, blockers: Array[Rect2]
) -> Array[Vector2]:
	var spans: Array[Vector2] = [Vector2(from, to)]
	for blocker: Rect2 in blockers:
		if blocker.end.y <= low or blocker.position.y >= high:
			continue
		var cut: Array[Vector2] = []
		for span: Vector2 in spans:
			var start: float = blocker.position.x - SPACING
			var end: float = blocker.end.x + SPACING
			if end <= span.x or start >= span.y:
				cut.append(span)
				continue
			if start > span.x:
				cut.append(Vector2(span.x, start))
			if end < span.y:
				cut.append(Vector2(end, span.y))
		spans = cut
	return spans


## The bands around one opening; returns the area they cover.
static func _frame(
	result: Array[OrnamentPlacement],
	opening: Rect2,
	height: float,
	density: Density,
	style: OrnamentStyle
) -> Rect2:
	var is_window: bool = opening.position.y > 0.05
	var outer: float = FRAME_GAP + FRAME_BAND
	var cover: Rect2 = opening.grow_individual(outer, 0.0, outer, 0.0)
	var ceiling: float = height - EAVE_DROP
	var top_y: float = opening.end.y + FRAME_GAP + FRAME_BAND * 0.5
	if top_y + FRAME_BAND * 0.5 <= ceiling:
		var top: OrnamentPlacement = OrnamentPlacement.make(
			style.frame,
			Vector2(opening.get_center().x, top_y),
			Vector2(_tiled(opening.size.x + outer * 2.0, FRAME_BAND), FRAME_BAND),
			true
		)
		result.append(top)
		cover = cover.merge(top.rect())
	if density == Density.SPARSE:
		return cover
	var bottom: float = opening.position.y - (outer if is_window else 0.0) + EDGE
	var side_top: float = opening.end.y + FRAME_GAP
	for side: float in [-1.0, 1.0]:
		var x: float = (
			opening.get_center().x + side * (opening.size.x * 0.5 + outer - FRAME_BAND * 0.5)
		)
		var band: OrnamentPlacement = OrnamentPlacement.make(
			style.frame,
			Vector2(x, (bottom + side_top) * 0.5),
			Vector2(FRAME_BAND, side_top - bottom),
			true
		)
		result.append(band)
	if is_window:
		var sill: OrnamentPlacement = OrnamentPlacement.make(
			style.frame,
			Vector2(opening.get_center().x, opening.position.y - FRAME_GAP - FRAME_BAND * 0.5),
			Vector2(_tiled(opening.size.x + outer * 2.0, FRAME_BAND), FRAME_BAND),
			true
		)
		result.append(sill)
		cover = cover.merge(sill.rect())
	var crest_y: float = top_y + FRAME_BAND * 0.5 + SPACING + CREST * 0.5
	if crest_y + CREST * 0.5 <= ceiling:
		var crest: OrnamentPlacement = OrnamentPlacement.make(
			style.small, Vector2(opening.get_center().x, crest_y), Vector2(CREST, CREST)
		)
		result.append(crest)
		cover = cover.merge(crest.rect())
		if density == Density.FULL:
			for side: float in [-1.0, 1.0]:
				var x: float = opening.get_center().x + side * (opening.size.x * 0.5 + outer)
				var corner: OrnamentPlacement = OrnamentPlacement.make(
					style.panels[1], Vector2(x, crest_y), Vector2(CREST, CREST) * 0.85
				)
				result.append(corner)
				cover = cover.merge(corner.rect())
	return cover


## One horizontal band split around the blockers, each piece a whole number of tiles.
static func _band_row(
	result: Array[OrnamentPlacement],
	motif: StringName,
	from: float,
	to: float,
	center_y: float,
	band_height: float,
	blockers: Array[Rect2],
	angle: float,
	minimum_tiles: float = 2.0
) -> void:
	var low: float = center_y - band_height * 0.5
	for span: Vector2 in free_spans(from, to, low, low + band_height, blockers):
		var width: float = _tiled(span.y - span.x, band_height, true)
		if width < band_height * minimum_tiles:
			continue
		result.append(
			OrnamentPlacement.make(
				motif,
				Vector2((span.x + span.y) * 0.5, center_y),
				Vector2(width, band_height),
				true,
				angle
			)
		)


## One large figure centred in every panel; long blank panels get two or three.
static func _panels(
	result: Array[OrnamentPlacement],
	from: float,
	to: float,
	low: float,
	high: float,
	blockers: Array[Rect2],
	density: Density,
	style: OrnamentStyle
) -> void:
	var spans: Array[Vector2] = free_spans(from, to, low, high, blockers)
	var scale: float = 0.5 if density == Density.FULL else 0.66
	var center_y: float = (low + high) * 0.5
	for index: int in spans.size():
		var span: Vector2 = spans[index]
		var width: float = span.y - span.x
		var size: float = minf(width * 0.85, (high - low) * scale)
		if size < 0.5 or (density == Density.FULL and width < WIDE_PANEL):
			continue
		var count: int = clampi(floori(width / (size * 1.6)), 1, 3)
		var middle: bool = spans.size() >= 3 and index == spans.size() / 2
		for slot: int in count:
			var motif: StringName = style.panels[1 if middle or (count == 3 and slot == 1) else 0]
			var x: float = span.x + width * (slot + 0.5) / count
			result.append(OrnamentPlacement.make(motif, Vector2(x, center_y), Vector2(size, size)))


## Rows of small figures over the rest of the wall, with dotted lines between them.
static func _registers(
	result: Array[OrnamentPlacement],
	from: float,
	to: float,
	low: float,
	high: float,
	frames: Array[Rect2],
	style: OrnamentStyle
) -> void:
	var blockers: Array[Rect2] = _taken(result) + frames
	var y: float = low
	var row: int = 0
	while y + JOINT <= high:
		var is_register: bool = row % 2 == 1
		var band_height: float = REGISTER if is_register else JOINT
		if y + band_height > high:
			band_height = JOINT
			is_register = false
		var motif: StringName = style.registers[(row / 2) % 2] if is_register else &"dots"
		var tiles: float = 1.0 if is_register else 2.0
		_band_row(result, motif, from, to, y + band_height * 0.5, band_height, blockers, 0.0, tiles)
		y += band_height + SPACING * 0.5
		row += 1


## Medium walls: a third of the free log joints get a dotted line.
static func _joints(
	result: Array[OrnamentPlacement],
	from: float,
	to: float,
	low: float,
	high: float,
	frames: Array[Rect2],
	rng: RandomNumberGenerator
) -> void:
	var blockers: Array[Rect2] = _taken(result) + frames
	var rows: Array[float] = []
	var v: float = ceilf(low / LOG_STEP) * LOG_STEP
	while v + JOINT * 0.5 <= high:
		rows.append(v)
		v += LOG_STEP
	var wanted: int = maxi(1, rows.size() / 3)
	for _pick: int in wanted:
		if rows.is_empty():
			return
		var joint: float = rows.pop_at(rng.randi() % rows.size())
		_band_row(result, &"dots", from, to, joint, JOINT, blockers, 0.0)


## Areas already painted, apart from the corner bands that run the full height.
static func _taken(result: Array[OrnamentPlacement]) -> Array[Rect2]:
	var taken: Array[Rect2] = []
	for placed: OrnamentPlacement in result.slice(2):
		taken.append(placed.bounds())
	return taken


## A width rounded down to whole tiles of a band (tiles are as wide as the band is high).
static func _tiled(width: float, band_height: float, down: bool = false) -> float:
	var tiles: float = width / band_height
	return (floorf(tiles) if down else maxf(roundf(tiles), 1.0)) * band_height


static func _capped(result: Array[OrnamentPlacement]) -> Array[OrnamentPlacement]:
	if result.size() > MAX_PLACEMENTS:
		result.resize(MAX_PLACEMENTS)
	return result
