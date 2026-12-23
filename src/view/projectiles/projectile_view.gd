class_name ProjectileView
extends Node3D
## Draws what is in flight from ProjectileSystem every frame: a nail is a short dark iron
## streak with a hot glint, a salt pot the clay pot model tumbling end over end, a water
## jet a lump of water shedding drops (WaterJetLook), the other creatures' sparks and curse
## bolts their own glowing shapes (CreatureShotLooks). The rules
## launch from the eye; the drawing starts at the muzzle and closes onto the true path over
## the first tenth of a second, so shots leave the gun and still land where aimed.

const CONVERGE_SECONDS: float = 0.1
const NAIL_LENGTH: float = 0.9
const POT_MODEL: String = "res://assets/models/viewmodels/salt_pot.glb"
const POT_SPIN: float = 11.0
const NAIL_GLINT: Color = Color("ff9a52")

var session: Session

var _drawn: Dictionary[int, Node3D] = {}
var _offsets: Dictionary[int, Vector3] = {}
var _nail_mesh: BoxMesh
var _pot_scene: PackedScene


func _ready() -> void:
	_nail_mesh = BoxMesh.new()
	_nail_mesh.size = Vector3(0.012, 0.012, NAIL_LENGTH)
	var iron: StandardMaterial3D = StandardMaterial3D.new()
	iron.albedo_color = Color("3a3634")
	iron.emission_enabled = true
	iron.emission = Palette.glow(NAIL_GLINT)
	iron.emission_energy_multiplier = 1.6
	iron.metallic = 0.8
	iron.roughness = 0.4
	_nail_mesh.material = iron
	Events.setting_changed.connect(
		func(key: StringName) -> void:
			if key == &"color_safe_palette" or key == &"":
				iron.emission = Palette.glow(NAIL_GLINT)
	)
	_pot_scene = load(POT_MODEL) if ResourceLoader.exists(POT_MODEL) else null
	if _pot_scene == null:
		push_error("Missing salt pot model %s" % POT_MODEL)


## A projectile left the weapon: remember how far the muzzle is from its true start.
func launched(shot: Projectile, muzzle: Vector3) -> void:
	_offsets[shot.id] = muzzle - shot.position


func clear() -> void:
	for id: int in _drawn.keys():
		_drawn[id].queue_free()
	_drawn.clear()
	_offsets.clear()


func _process(delta: float) -> void:
	if session == null:
		return
	var live: Dictionary[int, bool] = {}
	for shot: Projectile in session.projectiles.shots:
		if not shot.alive:
			continue
		live[shot.id] = true
		var node: Node3D = _drawn.get(shot.id, null)
		if node == null:
			node = _make(shot)
			_drawn[shot.id] = node
		var share: float = clampf(1.0 - shot.age / CONVERGE_SECONDS, 0.0, 1.0)
		var at: Vector3 = shot.position + _offsets.get(shot.id, Vector3.ZERO) * share
		_place(node, shot, at, delta)
	for id: int in _drawn.keys():
		if not live.has(id):
			_drawn[id].queue_free()
			_drawn.erase(id)
			_offsets.erase(id)


func _make(shot: Projectile) -> Node3D:
	if shot.def.look == &"water_jet":
		var jet: WaterJetLook = WaterJetLook.new()
		add_child(jet)
		return jet
	if shot.thrower == Projectile.Thrower.CREATURE:
		var thrown: Node3D = CreatureShotLooks.make(shot.def.look)
		add_child(thrown)
		return thrown
	if shot.def.look == &"salt_pot" and _pot_scene != null:
		var pot: Node3D = _pot_scene.instantiate()
		add_child(pot)
		return pot
	var nail: MeshInstance3D = MeshInstance3D.new()
	nail.mesh = _nail_mesh
	nail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(nail)
	return nail


func _place(node: Node3D, shot: Projectile, at: Vector3, delta: float) -> void:
	var heading: Vector3 = shot.velocity.normalized()
	if heading.length_squared() < 0.5:
		node.global_position = at
		return
	var up: Vector3 = Vector3.UP if absf(heading.y) < 0.95 else Vector3.RIGHT
	if shot.thrower == Projectile.Thrower.CREATURE:
		node.global_transform = Transform3D(Basis.looking_at(heading, up), at)
		return
	if shot.def.look == &"salt_pot":
		node.global_position = at
		node.rotate(heading.cross(Vector3.UP).normalized(), -POT_SPIN * delta)
		return
	node.global_transform = Transform3D(
		Basis.looking_at(heading, up), at - heading * NAIL_LENGTH * 0.5
	)
