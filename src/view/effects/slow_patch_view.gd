class_name SlowPatchView
extends Node3D
## Draws the patches a striga's curse bolts leave (SlowPatches): a violet disc with a grey
## hatch on whatever it landed on, fading over its two seconds. The hatch keeps it readable
## without its colour (art bible: colour is never the only signal).

const CURSE: Color = Color("9d7bd8")
const TEXTURE_SIZE: int = 128
const DEPTH: float = 2.4

var session: Session

var _drawn: Dictionary[SlowPatches.Patch, Decal] = {}
var _texture: ImageTexture


func _ready() -> void:
	_texture = ImageTexture.create_from_image(_hatch())


func clear() -> void:
	for decal: Decal in _drawn.values():
		decal.queue_free()
	_drawn.clear()


func _process(_delta: float) -> void:
	if session == null:
		return
	var live: Array[SlowPatches.Patch] = session.patches.patches
	for patch: SlowPatches.Patch in live:
		var decal: Decal = _drawn.get(patch, null)
		if decal == null:
			decal = _make(patch)
			_drawn[patch] = decal
		var left: float = clampf(patch.left / maxf(patch.seconds, 0.01), 0.0, 1.0)
		decal.modulate = Color(CURSE, minf(left * 3.0, 1.0))
		decal.emission_energy = 1.5 * left
	for patch: SlowPatches.Patch in _drawn.keys():
		if not live.has(patch):
			_drawn[patch].queue_free()
			_drawn.erase(patch)


func _make(patch: SlowPatches.Patch) -> Decal:
	var decal: Decal = Decal.new()
	decal.size = Vector3(patch.radius * 2.0, DEPTH, patch.radius * 2.0)
	decal.texture_albedo = _texture
	decal.texture_emission = _texture
	decal.upper_fade = 0.3
	decal.lower_fade = 0.3
	add_child(decal)
	decal.global_position = patch.position
	return decal


## A soft disc crossed by diagonal hatch lines, white on transparency (tinted violet).
static func _hatch() -> Image:
	var image: Image = Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var half: float = TEXTURE_SIZE * 0.5
	for y: int in TEXTURE_SIZE:
		for x: int in TEXTURE_SIZE:
			var reach: float = Vector2(x - half, y - half).length() / half
			var edge: float = clampf((1.0 - reach) * 5.0, 0.0, 1.0)
			var line: float = 1.0 if (x + y) % 16 < 5 else 0.35
			var ring: float = 1.0 if absf(reach - 0.88) < 0.05 else 0.0
			var alpha: float = edge * maxf(line * 0.75, ring)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return image
