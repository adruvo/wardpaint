class_name WeaponWheelView
extends Control
## The pad's weapon wheel on screen: six carved boards round the crosshair, slot 1 on top,
## each with the weapon's name, its slot and the ammunition it has left. The one the stick
## points at is painted over in limewash; weapons not carried stay dark. Opens with a short
## grow (a fade with reduced motion) and slows time to a quarter when the difficulty allows
## (WeaponWheel.slows). Time is set back whenever the wheel closes or the node leaves.

const RADIUS: float = 285.0
const BOARD: Vector2 = Vector2(310.0, 112.0)
const SLOW_TIME: float = 0.25
const NAME_SIZE: int = 28
const COUNT_SIZE: int = 34

var session: Session
var sampler: InputSampler

var _defs: Dictionary[int, WeaponDef] = {}
var _ammo: Dictionary[StringName, AmmoDef] = ContentLibrary.ammo()
var _pointed: int = 0
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for def: WeaponDef in ContentLibrary.weapons():
		_defs[def.slot] = def


func bind(level_session: Session, input_sampler: InputSampler) -> void:
	session = level_session
	sampler = input_sampler
	sampler.wheel_opened.connect(_open)
	sampler.wheel_closed.connect(_close)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _process(_delta: float) -> void:
	if not visible or sampler == null:
		return
	if get_tree().paused or not sampler.active:
		sampler.wheel.cancel()
		_close()
		return
	if sampler.wheel.pointed != _pointed:
		_pointed = sampler.wheel.pointed
		if _pointed > 0:
			Audio.play_ui(&"ui_hover")
	queue_redraw()


func _open() -> void:
	_pointed = 0
	visible = true
	pivot_offset = size * 0.5
	if WeaponWheel.slows(session.difficulty, session.run.time_trial):
		Engine.time_scale = SLOW_TIME
	Audio.play_ui(&"ui_click")
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_ignore_time_scale(true)
	modulate.a = 0.0
	scale = Vector2.ONE if Juice.reduced_motion else Vector2.ONE * 0.9
	_tween.tween_property(self, "modulate:a", 1.0, 0.08)
	_tween.parallel().tween_property(self, "scale", Vector2.ONE, 0.1)


func _close() -> void:
	Engine.time_scale = 1.0
	visible = false
	if sampler != null and sampler.wheel.pointed > 0:
		Audio.play_ui(&"ui_confirm")


func _draw() -> void:
	if session == null:
		return
	var centre: Vector2 = size * 0.5
	draw_circle(centre, RADIUS + BOARD.x * 0.62, Color(0.04, 0.05, 0.09, 0.55))
	var font: Font = get_theme_default_font()
	for slot: int in range(1, WeaponWheel.SLOTS + 1):
		var at: Vector2 = centre + WeaponWheel.direction(slot) * RADIUS
		_board(slot, Rect2(at - BOARD * 0.5, BOARD), font)


func _board(slot: int, area: Rect2, font: Font) -> void:
	var def: WeaponDef = _defs.get(slot, null)
	var carried: bool = def != null and session.player.weapons.has(def.id)
	HudDraw.frame(self, area)
	if slot == _pointed:
		draw_rect(area.grow(-3.0), Color(HudDraw.LIMEWASH, 0.9))
	var ink: Color = HudDraw.TIMBER if slot == _pointed else HudDraw.LIMEWASH
	if not carried:
		ink = Color(HudDraw.LIMEWASH, 0.25)
	var top: Vector2 = area.position + Vector2(14.0, 50.0)
	draw_string(font, top, str(slot), HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, ink)
	if def == null or not carried:
		return
	var name_at: Vector2 = top + Vector2(30.0, 0.0)
	var name_width: float = area.size.x - 56.0
	draw_string(
		font, name_at, tr(def.name_key), HORIZONTAL_ALIGNMENT_LEFT, name_width, NAME_SIZE, ink
	)
	if not def.uses_ammo() or not _ammo.has(def.ammo_type):
		return
	var line: Vector2 = area.position + Vector2(44.0, area.size.y - 22.0)
	HudDraw.ammo(self, _ammo[def.ammo_type].icon, line + Vector2(0.0, -32.0), 32.0)
	var count: String = str(session.player.ammo_of(def.ammo_type))
	draw_string(
		font, line + Vector2(40.0, 0.0), count, HORIZONTAL_ALIGNMENT_LEFT, -1, COUNT_SIZE, ink
	)
