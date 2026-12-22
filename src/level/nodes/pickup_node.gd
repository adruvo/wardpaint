class_name PickupNode
extends Area3D
## A pickup lying in the level: glows, bobs, has a soft ring under it and a warm light
## (art bible VFX "Pickups"). The level runner takes it when the player touches it; one
## the player cannot use stays (gdd "Health, armour, pickups").

signal touched(node: PickupNode)

const RING: Texture2D = preload("res://assets/textures/fx/ring.png")

var pickup_id: StringName = &""
## Unique id in the level, remembered by the run once taken (checkpoints).
var item_id: StringName = &""
var def: PickupDef
var still: bool = false

var _visual: Node3D
var _time: float = 0.0


func setup(pickup: PickupDef, unique_id: StringName) -> void:
	def = pickup
	pickup_id = pickup.id
	item_id = unique_id
	name = String(unique_id)


func _ready() -> void:
	collision_layer = 1 << 4
	collision_mask = 1 << 1
	monitorable = false
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = 0.9
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3.UP * 0.6
	add_child(collision)
	_visual = PickupVisual.make(def)
	_visual.position = Vector3.UP * 0.45
	add_child(_visual)
	var ring: Decal = Decal.new()
	ring.texture_albedo = RING
	# Albedo only: an emission texture would light the ring's whole square, not its shape.
	ring.modulate = Color(1.0, 0.86, 0.6, 0.8)
	ring.size = Vector3(1.3, 0.6, 1.3)
	add_child(ring)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.light_color = Color("ffcf8a")
	glow.light_energy = 0.6
	glow.omni_range = 2.2
	glow.position = Vector3.UP * 0.6
	add_child(glow)
	body_entered.connect(_on_body)


func _process(delta: float) -> void:
	if still:
		return
	_time += delta
	_visual.position.y = 0.45 + sin(_time * 2.4) * 0.07
	_visual.rotation.y += delta * 1.2


func _on_body(body: Node3D) -> void:
	if body is PlayerBody:
		touched.emit(self)


## Asks again while the player stands on it (a full player may become able to use it).
func overlapping_player() -> bool:
	for body: Node3D in get_overlapping_bodies():
		if body is PlayerBody:
			return true
	return false
