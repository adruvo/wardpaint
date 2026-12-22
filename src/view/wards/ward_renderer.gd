class_name WardRenderer
extends Node3D
## Shows the player's wards through the same ornament renderer as the houses: writes the
## global ward_data texture every frame (position, motif cell, stroke progress, wet sheen,
## glow, fade) that every limewash-capable surface reads. Adds the flames that lick along a
## live sun, its warm light, and the placement preview: a thin outline where the ward
## would land, crossed when it cannot be painted there.

const ROWS: int = 4
const PREVIEW_ROW: int = 3
const DRY_SECONDS: float = 2.0
const LIVE_GLOW_SECONDS: float = 0.45
const FADE_OUT_SECONDS: float = 0.5
const IGNITE_FLARE: float = 0.6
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
	var gone_for: float = -1.0


func _ready() -> void:
	_image = Image.create_empty(4, ROWS, false, Image.FORMAT_RGBAF)
	_texture = ImageTexture.create_from_image(_image)
	RenderingServer.global_shader_parameter_set(&"ward_data", _texture)
	motif_cells = OrnamentLibrary.cells()


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"ward_data", load(EMPTY))


func on_event(event: WardEvent) -> void:
	match event.kind:
		WardEvent.Kind.STARTED:
			_visuals[event.ward.id] = _make_visual(event.ward)
		WardEvent.Kind.LIVE:
			var live: WardVisual = _visuals.get(event.ward.id, null)
			if live != null:
				live.flames.emitting = event.ward.def.effect == WardDef.Effect.BURN
		WardEvent.Kind.IGNITED:
			var lit: WardVisual = _visuals.get(event.ward.id, null)
			if lit != null:
				lit.flare = IGNITE_FLARE
		WardEvent.Kind.GONE:
			var ending: WardVisual = _visuals.get(event.ward.id, null)
			if ending != null:
				ending.gone_for = 0.0
				ending.flames.emitting = false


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
		visual.flare = maxf(visual.flare - delta, 0.0)
		if row < PREVIEW_ROW:
			_write(row, visual)
			row += 1
	_write_preview()
	_texture.update(_image)


func _write(row: int, visual: WardVisual) -> void:
	var ward: Ward = visual.ward
	var tangent: Vector3 = _tangent(ward.normal)
	var progress: float = ward.stroke_progress()
	var dry: float = clampf(ward.live_age / DRY_SECONDS, 0.0, 1.0)
	var wet: float = 1.0 - dry if ward.stage != Ward.Stage.PAINTING else 1.0
	var glow: float = 0.0
	if ward.stage == Ward.Stage.LIVE and ward.live_age < LIVE_GLOW_SECONDS:
		glow = 1.0 - ward.live_age / LIVE_GLOW_SECONDS
	glow = maxf(glow, visual.flare / IGNITE_FLARE)
	if ward.acts() and ward.def.effect == WardDef.Effect.BURN:
		glow = maxf(glow, 0.12 + 0.05 * sin(Time.get_ticks_msec() * 0.011 + float(ward.id)))
	var opacity: float = 1.0
	if ward.warning():
		opacity = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.018))
	if visual.gone_for >= 0.0:
		opacity = 1.0 - visual.gone_for / FADE_OUT_SECONDS
	var cell: float = _cell_of(ward.def)
	_image.set_pixel(
		0, row, Color(ward.position.x, ward.position.y, ward.position.z, ward.def.size)
	)
	_image.set_pixel(1, row, Color(ward.normal.x, ward.normal.y, ward.normal.z, cell))
	_image.set_pixel(2, row, Color(tangent.x, tangent.y, tangent.z, progress))
	_image.set_pixel(3, row, Color(wet, glow, opacity, 0.0))
	visual.light.light_energy = (0.6 + glow * 2.5) * opacity if ward.acts() else 0.15 * progress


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
	var tangent: Vector3 = _tangent(report.normal)
	var cell: float = _cell_of(def)
	var at: Vector3 = report.point
	_image.set_pixel(0, PREVIEW_ROW, Color(at.x, at.y, at.z, def.size))
	_image.set_pixel(1, PREVIEW_ROW, Color(report.normal.x, report.normal.y, report.normal.z, cell))
	_image.set_pixel(2, PREVIEW_ROW, Color(tangent.x, tangent.y, tangent.z, 1.0))
	_image.set_pixel(3, PREVIEW_ROW, Color(0.0, 0.0, 0.35, mode))


func _cell_of(def: WardDef) -> float:
	if not motif_cells.has(def.motif):
		push_error("Ward motif %s is not in the ornament atlas" % def.motif)
		return 0.0
	return float(motif_cells[def.motif])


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
	visual.light.light_color = Color("ffb35c")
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


## A direction lying in the surface, so the motif keeps a stable "up" on floors and walls.
static func _tangent(normal: Vector3) -> Vector3:
	var reference: Vector3 = Vector3.FORWARD if absf(normal.y) > 0.7 else Vector3.UP
	var side: Vector3 = reference.cross(normal).normalized()
	return normal.cross(side).normalized() if absf(normal.y) <= 0.7 else side
