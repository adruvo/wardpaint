class_name Hud
extends CanvasLayer
## The in-level HUD (art bible "HUD"): corners only. Bottom left health and sheepskin on a
## carved board, bottom right ammo, the limewash bucket and the selected ward, top left
## keys, top right the time trial clock. In the middle only the crosshair, hit markers,
## damage arcs, one-line prompts, short messages and sound captions.

const ATLAS: Texture2D = preload("res://assets/textures/ornament/ornament_atlas.png")
const ICON_SHADER: Shader = preload("res://assets/shaders/ornament_icon.gdshader")
const MESSAGE_SECONDS: float = 2.6
const CAPTION_SECONDS: float = 2.4
const PROMPT_USES: int = 3

var session: Session
var show_clock: bool = false

var _crosshair: Crosshair
var _arcs: DamageArcs
var _health: Label
var _armour: Label
var _ammo: Label
var _cost: Label
var _clock: Label
var _prompt: Label
var _message: Label
var _caption: Label
var _corners: HudCorners
var _ward_icon: TextureRect
var _ward_material: ShaderMaterial
var _prompt_action: StringName = &""
var _message_left: float = 0.0
var _caption_left: float = 0.0
var _cells: Dictionary[StringName, int] = {}


func _ready() -> void:
	layer = 5
	_cells = OrnamentLibrary.cells()
	var root: Control = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_arcs = DamageArcs.new()
	root.add_child(_arcs)
	_corners = HudCorners.new()
	root.add_child(_corners)
	_crosshair = Crosshair.new()
	root.add_child(_crosshair)
	_health = _label(root, 64, Color("e04a52"), Vector2(0, 1), Vector2(70, -134))
	_armour = _label(root, 40, Color("f2eee3"), Vector2(0, 1), Vector2(306, -114))
	_ammo = _label(root, 64, Color("f2eee3"), Vector2(1, 1), Vector2(-396, -134))
	_cost = _label(root, 24, Color("aeb8c6"), Vector2(1, 1), Vector2(-122, -66))
	_clock = _label(root, 44, Color("f2eee3"), Vector2(1, 0), Vector2(-250, 36))
	_prompt = _centered(root, 34, 0.7)
	_message = _centered(root, 30, 0.62)
	_caption = _centered(root, 26, 0.86)
	_ward_material = ShaderMaterial.new()
	_ward_material.shader = ICON_SHADER
	_ward_material.set_shader_parameter(&"atlas", ATLAS)
	_ward_icon = TextureRect.new()
	_ward_icon.texture = PlaceholderTexture2D.new()
	_ward_icon.material = _ward_material
	_ward_icon.custom_minimum_size = Vector2(64, 64)
	_ward_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ward_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_ward_icon)
	place(_ward_icon, Vector2(1, 1), Vector2(-146, -134))


func bind(level_session: Session, camera: Camera3D) -> void:
	session = level_session
	_arcs.camera = camera
	_corners.session = level_session


func _process(delta: float) -> void:
	if session == null:
		return
	var player: PlayerState = session.player
	_health.text = str(ceili(player.health))
	_armour.text = str(ceili(player.armour))
	var weapon: WeaponDef = session.weapons.current_def()
	_ammo.visible = weapon != null and weapon.uses_ammo()
	if _ammo.visible:
		_ammo.text = str(player.ammo_of(weapon.ammo_type))
	var ward: WardDef = session.wards.defs.get(session.wards.selected, null)
	var has_ward: bool = ward != null and player.wards.has(ward.id)
	_ward_icon.visible = has_ward
	_cost.visible = has_ward
	if has_ward:
		var cell: int = _cells.get(ward.motif, 0)
		_ward_material.set_shader_parameter(&"cell", float(cell))
		var cost: float = session.wards.cost_of(ward)
		var affordable: bool = player.limewash + 0.001 >= cost
		_ward_material.set_shader_parameter(
			&"paint", Color("f2eee3") if affordable else Color(0.68, 0.72, 0.78, 0.45)
		)
		_cost.text = str(roundi(cost))
	_clock.visible = show_clock
	if show_clock:
		_clock.text = RunClock.format(session.run.elapsed_ms())
	_message_left = maxf(_message_left - delta, 0.0)
	_message.modulate.a = clampf(_message_left / 0.4, 0.0, 1.0)
	_caption_left = maxf(_caption_left - delta, 0.0)
	_caption.modulate.a = clampf(_caption_left / 0.4, 0.0, 1.0)
	if _prompt_action != &"" and Input.is_action_just_pressed(_prompt_action):
		_count_prompt_use(_prompt_action)
		_prompt_action = &""
		Juice.fade_out(_prompt, 0.3)


func hit_marker(weak_point: bool) -> void:
	_crosshair.hit(weak_point)


func kill_marker() -> void:
	_crosshair.kill()


func damage_from(from: Vector3, amount: float) -> void:
	_arcs.add(from, amount)


## A one-line prompt with the device's glyph, shown until the action is used; never again
## once the action was used three times (gdd "Onboarding").
func prompt(text_key: String, action: StringName) -> void:
	if not Settings.data.prompts or _prompt_uses(action) >= PROMPT_USES:
		return
	_prompt.text = "%s  [%s]" % [tr(text_key), InputHints.glyph(action)]
	_prompt_action = action
	_prompt.modulate.a = 1.0
	Juice.pop(_prompt)


func message(text: String) -> void:
	_message.text = text
	_message_left = MESSAGE_SECONDS


func picked(def: PickupDef) -> void:
	message(tr(def.name_key))


func ward_refused(reason: WardEvent.Reason) -> void:
	match reason:
		WardEvent.Reason.NO_LIMEWASH:
			message(tr("HUD_NO_LIMEWASH"))
		WardEvent.Reason.BAD_SURFACE:
			message(tr("HUD_BAD_SURFACE"))
		WardEvent.Reason.TOO_FAR:
			message(tr("HUD_TOO_FAR"))


func caption(key: String, direction: String) -> void:
	if not Settings.data.captions:
		return
	_caption.text = "[%s, %s]" % [tr(key), tr(direction)]
	_caption_left = CAPTION_SECONDS


func _prompt_uses(action: StringName) -> int:
	var counts: Variant = Save.data.get("prompts", {})
	if counts is Dictionary:
		var table: Dictionary = counts
		var value: Variant = table.get(String(action), 0)
		if value is int or value is float:
			var number: float = value
			return int(number)
	return 0


func _count_prompt_use(action: StringName) -> void:
	var counts: Variant = Save.data.get("prompts", {})
	var table: Dictionary = counts if counts is Dictionary else {}
	table[String(action)] = _prompt_uses(action) + 1
	Save.data["prompts"] = table


## Pins a control's top left corner at an offset from an anchor point of its parent
## (0..1 on each axis); the control keeps its minimum size.
static func place(control: Control, anchor: Vector2, offset: Vector2) -> void:
	control.anchor_left = anchor.x
	control.anchor_right = anchor.x
	control.anchor_top = anchor.y
	control.anchor_bottom = anchor.y
	control.offset_left = offset.x
	control.offset_right = offset.x
	control.offset_top = offset.y
	control.offset_bottom = offset.y
	control.grow_horizontal = Control.GROW_DIRECTION_END
	control.grow_vertical = Control.GROW_DIRECTION_END


static func _label(
	parent: Control, font_size: int, color: Color, anchor: Vector2, offset: Vector2
) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override(&"outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	place(label, anchor, offset)
	return label


static func _centered(parent: Control, font_size: int, height: float) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", Color("f2eee3"))
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override(&"outline_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.anchor_left = 0.0
	label.anchor_right = 1.0
	label.anchor_top = height
	label.anchor_bottom = height
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.modulate.a = 0.0
	parent.add_child(label)
	return label
