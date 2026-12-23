class_name MotifIcon
extends TextureRect
## One motif of the ornament atlas painted flat in a colour (results stamp, chapter screen
## par stamp, demo end card). The motif is a cell of content/ornament/motifs.json.

const ATLAS: Texture2D = preload("res://assets/textures/ornament/ornament_atlas.png")
const ICON_SHADER: Shader = preload("res://assets/shaders/ornament_icon.gdshader")


static func create(motif: StringName, paint: Color, side: float) -> MotifIcon:
	var icon: MotifIcon = MotifIcon.new()
	icon.texture = PlaceholderTexture2D.new()
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = ICON_SHADER
	material.set_shader_parameter(&"atlas", ATLAS)
	var cells: Dictionary[StringName, int] = OrnamentLibrary.cells()
	var cell: int = cells[motif] if cells.has(motif) else 0
	material.set_shader_parameter(&"cell", float(cell))
	material.set_shader_parameter(&"paint", paint)
	icon.material = material
	icon.custom_minimum_size = Vector2(side, side)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.pivot_offset = Vector2(side, side) * 0.5
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


## Changes the colour the motif is painted in.
func paint(color: Color) -> void:
	var shader_material: ShaderMaterial = material
	shader_material.set_shader_parameter(&"paint", color)
