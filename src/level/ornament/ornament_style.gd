class_name OrnamentStyle
extends RefCounted
## The hand of one painter: which bands and figures a house uses. Every wall of a house
## shares its style (a house reads as one piece of work), and the style comes from the
## house seed, so neighbours differ (art bible "The ornament system").

const CORNER_BANDS: Array[StringName] = [
	&"teeth", &"zigzag", &"double_zigzag", &"diamond_chain", &"comb"
]
const FRAME_BANDS: Array[StringName] = [&"zigzag", &"diamond_chain", &"comb", &"dots"]
const EAVE_BANDS: Array[StringName] = [&"teeth", &"zigzag", &"comb"]
const PLINTH_BANDS: Array[StringName] = [&"zigzag", &"double_zigzag", &"diamond_chain", &"hook_row"]
const RAKE_BANDS: Array[StringName] = [&"zigzag", &"diamond_chain", &"comb", &"dots"]
const REGISTER_BANDS: Array[StringName] = [
	&"rosette_row", &"heart_row", &"cross_row", &"sprig_row", &"star_row", &"hook_row"
]
const PANEL_MOTIFS: Array[StringName] = [
	&"sun_twelve", &"sun_dotted", &"star", &"heart", &"tree", &"knot", &"rosette_eight", &"tulip"
]
const SMALL_MOTIFS: Array[StringName] = [
	&"rosette_small", &"diamond", &"cross", &"spiral", &"heart", &"tulip"
]
const GABLE_MOTIFS: Array[StringName] = [
	&"sun_twelve", &"tree", &"sun_dotted", &"rosette_eight", &"star"
]
const JOINT_BAND: StringName = &"dots"

var corner: StringName
var frame: StringName
var eave: StringName
var plinth: StringName
var rake: StringName
## Two registers that alternate up a fully painted wall.
var registers: Array[StringName] = []
## The main panel figure and the one of the middle panel when a wall has three or more.
var panels: Array[StringName] = []
var small: StringName
var gable: StringName


static func pick(seed_value: int) -> OrnamentStyle:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(seed_value * 7919 + 17)
	var style: OrnamentStyle = OrnamentStyle.new()
	style.corner = _one(rng, CORNER_BANDS)
	style.frame = _one(rng, FRAME_BANDS)
	style.eave = _one(rng, EAVE_BANDS)
	style.plinth = _one(rng, PLINTH_BANDS)
	style.rake = _one(rng, RAKE_BANDS)
	style.registers = _two(rng, REGISTER_BANDS)
	style.panels = _two(rng, PANEL_MOTIFS)
	style.small = _one(rng, SMALL_MOTIFS)
	style.gable = _one(rng, GABLE_MOTIFS)
	return style


## Every id a style can name, for the atlas check.
static func all_ids() -> Array[StringName]:
	var ids: Array[StringName] = [JOINT_BAND]
	for list: Array[StringName] in [
		CORNER_BANDS,
		FRAME_BANDS,
		EAVE_BANDS,
		PLINTH_BANDS,
		RAKE_BANDS,
		REGISTER_BANDS,
		PANEL_MOTIFS,
		SMALL_MOTIFS,
		GABLE_MOTIFS
	]:
		for id: StringName in list:
			if not ids.has(id):
				ids.append(id)
	return ids


static func _one(rng: RandomNumberGenerator, list: Array[StringName]) -> StringName:
	return list[rng.randi() % list.size()]


static func _two(rng: RandomNumberGenerator, list: Array[StringName]) -> Array[StringName]:
	var first: int = rng.randi() % list.size()
	var second: int = (first + 1 + rng.randi() % (list.size() - 1)) % list.size()
	return [list[first], list[second]]
