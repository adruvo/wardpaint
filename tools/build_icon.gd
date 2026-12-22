extends SceneTree
## Draws the app icon in code and writes the icon and the boot splash into assets/icon.
## The picture itself is tools/icon_art.gd, the only file a game changes.
## Needs a real window (it renders): tools\build_icon.cmd
##
## The art is drawn as a background and a foreground layer with a safe margin; the icon is
## the middle 72/108 of foreground over background, the splash is the foreground alone.

const ART: String = "res://tools/icon_art.gd"
const OUT: String = "res://assets/icon"
const LAYER: int = 1536
const VISIBLE: float = 72.0 / 108.0

var _frame: int = 0
var _back: SubViewport
var _front: SubViewport


func _init() -> void:
	var script: GDScript = load(ART)
	var art: Object = script.new()
	_back = _layer(art.call("background", LAYER), false)
	_front = _layer(art.call("foreground", LAYER), true)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 8:
		return false
	var back: Image = _read(_back)
	var front: Image = _read(_front)
	var whole: Image = back.duplicate()
	whole.blend_rect(front, Rect2i(0, 0, LAYER, LAYER), Vector2i.ZERO)
	var side: int = roundi(LAYER * VISIBLE)
	@warning_ignore("integer_division")
	var corner: int = (LAYER - side) / 2
	var icon: Image = whole.get_region(Rect2i(corner, corner, side, side))
	_save(icon, 512, "icon")
	_save(front, 768, "splash")
	print("Icons written to %s" % OUT)
	return true


func _layer(content: Variant, transparent: bool) -> SubViewport:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(LAYER, LAYER)
	viewport.own_world_3d = true
	viewport.transparent_bg = transparent
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	if content is Node:
		var node: Node = content
		viewport.add_child(node)
	return viewport


func _read(viewport: SubViewport) -> Image:
	var image: Image = viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _save(source: Image, size: int, file: String) -> void:
	var image: Image = source.duplicate()
	if image.get_width() != size:
		image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	image.save_png("%s/%s.png" % [OUT, file])
