class_name WardRenderer
extends Node3D
## Shows the player's wards through the same ornament renderer as the houses: writes the
## global ward_data texture every frame (position, motif cell, stroke progress, wet sheen,
## glow and its colour, strip width, the creatures' counters, fade) that every
## limewash-capable surface reads. Adds the flames that lick along a live sun, each ward's
## light, and the placement preview: a thin outline where the ward would land, crossed when
## it cannot be painted there.

const ROWS: int = 4
const COLUMNS: int = 6
const PREVIEW_ROW: int = 3
const DRY_SECONDS: float = 2.0
const LIVE_GLOW_SECONDS: float = 0.45
const FADE_OUT_SECONDS: float = 0.5
const IGNITE_FLARE: float = 0.6
const PULSE_SECONDS: float = 0.5
const EMPTY: String = "res://assets/textures/ward_data_empty.png"

var session: Session
var loop: GameLoop
var eye: Node3D
var motif_cells: Dictionary[StringName, int] = {}

var _image: Image
var _texture: ImageTexture
var _visuals: Dictionary[int, WardVisual] = {}


class WardVisual:
	var ward: Ward
	var flames: GPUParticles3D
	var light: OmniLight3D
	var flare: float = 0.0
	var pulse: float = 0.0
	var gone_for: float = -1.0
	var washed_for: float = -1.0


func _ready() -> void:
	_image = Image.create_empty(COLUMNS, ROWS, false, Image.FORMAT_RGBAF)
	_texture = ImageTexture.create_from_image(_image)
	RenderingServer.global_shader_parameter_set(&"ward_data", _texture)
	motif_cells = OrnamentLibrary.cells()


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"ward_data", load(EMPTY))


func on_event(event: WardEvent) -> void:
	var placed: bool = event.kind == WardEvent.Kind.LIVE and not _visuals.has(event.ward.id)
	if event.kind == WardEvent.Kind.STARTED or placed:
		# A placed ward (the lantern keeper's sun) goes live without a stroke.
		_visuals[event.ward.id] = _make_visual(event.ward)
		if not placed:
			return
	var visual: WardVisual = _visuals.get(event.ward.id if event.ward != null else -1, null)
	if visual == null:
		return
	match event.kind:
		WardEvent.Kind.LIVE:
			visual.flames.emitting = event.ward.def.effect == WardDef.Effect.BURN
		WardEvent.Kind.IGNITED:
			visual.flare = IGNITE_FLARE
		WardEvent.Kind.BOUND, WardEvent.Kind.REPELLED:
			visual.pulse = PULSE_SECONDS
		WardEvent.Kind.WASHED:
			# Water puts the fire out at once (a puff of steam, FeedbackHub), so the paint
			# running off the lines is what the eye sees next, never flames over it.
			visual.washed_for = 0.0
			visual.flames.emitting = false
			visual.flames.visible = false
		WardEvent.Kind.GONE:
			visual.gone_for = 0.0
			visual.flames.emitting = false


func _process(delta: float) -> void:
	_image.fill(Color(0, 0, 0, 0))
	var row: int = 0
	for ward_id: int in _visuals.keys():
		var visual: WardVisual = _visuals[ward_id]
		if visual.gone_for >= 0.0:
			visual.gone_for += delta
			if visual.gone_for >= FADE_OUT_SECONDS:
				_drop(ward_id)
				continue
		if visual.washed_for >= 0.0:
			visual.washed_for += delta
		visual.flare = maxf(visual.flare - delta, 0.0)
		visual.pulse = maxf(visual.pulse - delta, 0.0)
		if row < PREVIEW_ROW:
			_write(row, visual)
			row += 1
	_write_preview()
	_texture.update(_image)


func _write(row: int, visual: WardVisual) -> void:
	var ward: Ward = visual.ward
	var progress: float = ward.stroke_progress()
	var dry: float = clampf(ward.live_age / DRY_SECONDS, 0.0, 1.0)
	var wet: float = 1.0 - dry if ward.stage != Ward.Stage.PAINTING else 1.0
	var glow: float = 0.0
	if ward.stage == Ward.Stage.LIVE and ward.live_age < LIVE_GLOW_SECONDS:
		glow = 1.0 - ward.live_age / LIVE_GLOW_SECONDS
	glow = maxf(glow, visual.flare / IGNITE_FLARE)
	if ward.acts():
		glow = maxf(glow, resting_glow(ward, Time.get_ticks_msec() * 0.001))
	var opacity: float = 1.0
	if ward.warning() and not ward.washed:
		opacity = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.018))
	if visual.gone_for >= 0.0:
		opacity = 1.0 - visual.gone_for / FADE_OUT_SECONDS
	var washed: float = clampf(visual.washed_for / WardField.WASH_SECONDS, 0.0, 1.0)
	if visual.washed_for < 0.0:
		washed = 0.0
	var pulse: float = visual.pulse / PULSE_SECONDS
	var def: WardDef = ward.def
	var tangent: Vector3 = _tangent_of(def, ward.normal, ward.along)
	var at: Vector3 = ward.position
	_image.set_pixel(0, row, Color(at.x, at.y, at.z, def.size))
	_image.set_pixel(1, row, Color(ward.normal.x, ward.normal.y, ward.normal.z, _cell_of(def)))
	_image.set_pixel(2, row, Color(tangent.x, tangent.y, tangent.z, progress))
	_image.set_pixel(3, row, Color(wet, glow, opacity, 0.0))
	_image.set_pixel(4, row, Color(Palette.glow(def.glow_color), _strip_of(def)))
	_image.set_pixel(5, row, Color(ward.erase_progress, washed, ward.smear, pulse))
	var lit: float = (0.5 + glow * 2.5 + pulse * 1.5) * opacity * (1.0 - washed)
	visual.light.light_energy = FlashLimit.light(lit) if ward.acts() else 0.15 * progress * opacity


## The glow a live ward keeps between events: a sun's flicker, a knot's slow breathing,
## a star as bright as the pushes it has left.
static func resting_glow(ward: Ward, seconds: float) -> float:
	match ward.def.effect:
		WardDef.Effect.BURN:
			return 0.12 + 0.05 * sin(seconds * 11.0 + float(ward.id))
		WardDef.Effect.BIND:
			return 0.1 + 0.08 * (0.5 + 0.5 * sin(seconds * 2.4 + float(ward.id)))
		WardDef.Effect.REPEL:
			return 0.06 + 0.16 * float(ward.charges) / float(maxi(ward.def.charges, 1))
	return 0.0


## Removes every ward's flames and light (checkpoint restart).
func clear() -> void:
	for ward_id: int in _visuals.keys():
		_drop(ward_id)


func _write_preview() -> void:
	if session == null or eye == null or loop == null or loop.query == null:
		return
	var field: WardField = session.wards
	var player: PlayerState = session.player
	var query: GodotWorldQuery = loop.query
	if field.selected == &"" or not player.wards.has(field.selected) or field.is_painting():
		return
	var def: WardDef = field.defs[field.selected]
	var forward: Vector3 = -eye.global_basis.z
	var report: SurfaceReport = query.surface(eye.global_position, forward, def.max_distance + 0.5)
	if not report.hit or report.distance > def.max_distance + 0.5:
		return
	var reason: WardEvent.Reason = field.check(report, player)
	var mode: float = 1.0 if reason == WardEvent.Reason.NONE else 2.0
	var surface: int = field.surface_of(report.normal, def)
	var along: Vector3 = WardField.along_for(
		Ward.Surface.WALL if surface == Ward.Surface.WALL else Ward.Surface.FLOOR,
		report.normal,
		forward
	)
	var tangent: Vector3 = _tangent_of(def, report.normal, along)
	var at: Vector3 = report.point
	var normal: Vector3 = report.normal
	_image.set_pixel(0, PREVIEW_ROW, Color(at.x, at.y, at.z, def.size))
	_image.set_pixel(1, PREVIEW_ROW, Color(normal.x, normal.y, normal.z, _cell_of(def)))
	_image.set_pixel(2, PREVIEW_ROW, Color(tangent.x, tangent.y, tangent.z, 1.0))
	_image.set_pixel(3, PREVIEW_ROW, Color(0.0, 0.0, 0.35, mode))
	_image.set_pixel(4, PREVIEW_ROW, Color(Palette.glow(def.glow_color), _strip_of(def)))


func _cell_of(def: WardDef) -> float:
	if not motif_cells.has(def.motif):
		push_error("Ward motif %s is not in the ornament atlas" % def.motif)
		return 0.0
	return float(motif_cells[def.motif])


static func _strip_of(def: WardDef) -> float:
	return def.width if def.shape == WardDef.Shape.LINE else 0.0


func _make_visual(ward: Ward) -> WardVisual:
	var visual: WardVisual = WardVisual.new()
	visual.ward = ward
	visual.flames = ParticleKit.make(ParticleKit.Kind.FLAME_LICKS)
	var process: ParticleProcessMaterial = visual.flames.process_material
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
	process.emission_ring_radius = ward.radius() * 0.8
	process.emission_ring_inner_radius = ward.radius() * 0.15
	process.emission_ring_height = 0.02
	add_child(visual.flames)
	var up: Vector3 = Vector3.UP if absf(ward.normal.y) < 0.95 else Vector3.FORWARD
	visual.flames.global_transform = Transform3D(
		Basis.looking_at(-ward.normal, up), ward.position + ward.normal * 0.05
	)
	visual.light = OmniLight3D.new()
	visual.light.light_color = Palette.glow(ward.def.glow_color)
	visual.light.omni_range = 5.5
	visual.light.light_energy = 0.0
	add_child(visual.light)
	visual.light.global_position = ward.position + ward.normal * 0.6
	return visual


func _drop(ward_id: int) -> void:
	var visual: WardVisual = _visuals[ward_id]
	visual.flames.queue_free()
	visual.light.queue_free()
	_visuals.erase(ward_id)


## The motif's "up" in the surface: a strip runs along its own direction, a disc keeps a
## stable up on floors and walls.
static func _tangent_of(def: WardDef, normal: Vector3, along: Vector3) -> Vector3:
	if def.shape == WardDef.Shape.LINE:
		return along
	var reference: Vector3 = Vector3.FORWARD if absf(normal.y) > 0.7 else Vector3.UP
	var side: Vector3 = reference.cross(normal).normalized()
	return normal.cross(side).normalized() if absf(normal.y) <= 0.7 else side
