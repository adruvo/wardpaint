class_name PickupLooks
extends RefCounted
## The looks of the milestone 2 pickups, in the same few shapes as PickupVisual: the
## pepperbox, the nail crank with its drum, the sling with a pot, the long bear rifle, a
## cartridge box, a nail keg, a basket of salt pots, and the ward buckets ringed in their
## glow (cold blue knot, white star).

const FLAT: Vector3 = Vector3.ZERO


## Adds the look of a pickup to root; false when the id has none here.
static func build(root: Node3D, id: StringName) -> bool:
	match id:
		&"revolver":
			_revolver(root)
		&"nail_crank":
			_nail_crank(root)
		&"sling":
			_sling(root)
		&"rifle":
			_rifle(root)
		&"bullets":
			PickupVisual.add(root, PickupVisual.box(Vector3(0.3, 0.14, 0.2)), &"paper", FLAT, FLAT)
			for index: int in 5:
				var at: Vector3 = Vector3(-0.1 + index * 0.05, 0.1, 0.0)
				PickupVisual.add(root, PickupVisual.cylinder(0.018, 0.1), &"brass", at, FLAT)
		&"nails":
			PickupVisual.add(root, PickupVisual.cylinder(0.16, 0.3), &"grey_wood", FLAT, FLAT)
			PickupVisual.add(
				root, PickupVisual.cylinder(0.17, 0.03), &"iron", Vector3(0, 0.1, 0), FLAT
			)
			for index: int in 6:
				var turn: Vector3 = Vector3(0.3 * (index - 2.5) * 0.4, 0.0, 0.25 * (index % 3 - 1))
				var at: Vector3 = Vector3(-0.08 + index * 0.03, 0.2, 0.02 * (index % 2))
				PickupVisual.add(
					root, PickupVisual.box(Vector3(0.012, 0.14, 0.012)), &"iron", at, turn
				)
		&"salt_pots":
			for index: int in 3:
				var at: Vector3 = Vector3(-0.14 + index * 0.14, 0.0, 0.03 * (index % 2))
				_pot(root, at)
		&"knot_ward", &"star_ward":
			_ward_bucket(root, &"glow_knot" if id == &"knot_ward" else &"glow_star")
		_:
			return false
	return true


static func _revolver(root: Node3D) -> void:
	PickupVisual.add(
		root,
		PickupVisual.cylinder(0.06, 0.16),
		&"iron",
		Vector3(0.05, 0.04, 0),
		Vector3(0, 0, PI * 0.5)
	)
	PickupVisual.add(
		root, PickupVisual.box(Vector3(0.2, 0.04, 0.04)), &"iron", Vector3(0.2, 0.06, 0), FLAT
	)
	PickupVisual.add(
		root,
		PickupVisual.box(Vector3(0.07, 0.18, 0.05)),
		&"pale_wood",
		Vector3(-0.08, -0.06, 0),
		Vector3(0, 0, 0.35)
	)


static func _nail_crank(root: Node3D) -> void:
	PickupVisual.add(
		root,
		PickupVisual.cylinder(0.11, 0.24),
		&"iron",
		Vector3(0.05, 0.05, 0),
		Vector3(0, 0, PI * 0.5)
	)
	PickupVisual.add(
		root, PickupVisual.box(Vector3(0.55, 0.05, 0.05)), &"iron", Vector3(0.25, 0.05, 0), FLAT
	)
	PickupVisual.add(
		root,
		PickupVisual.box(Vector3(0.35, 0.1, 0.08)),
		&"pale_wood",
		Vector3(-0.3, 0.0, 0),
		Vector3(0, 0, -0.1)
	)
	PickupVisual.add(
		root, PickupVisual.box(Vector3(0.03, 0.16, 0.03)), &"brass", Vector3(0.05, 0.05, 0.16), FLAT
	)


static func _sling(root: Node3D) -> void:
	PickupVisual.add(
		root, PickupVisual.box(Vector3(0.6, 0.02, 0.05)), &"fleece", FLAT, Vector3(0, 0.3, 0)
	)
	PickupVisual.add(
		root, PickupVisual.box(Vector3(0.12, 0.03, 0.1)), &"cloth_red", Vector3(0.0, 0.01, 0), FLAT
	)
	_pot(root, Vector3(0.0, 0.08, 0.0))


static func _rifle(root: Node3D) -> void:
	PickupVisual.add(
		root, PickupVisual.box(Vector3(1.05, 0.045, 0.045)), &"iron", Vector3(0.2, 0.03, 0), FLAT
	)
	PickupVisual.add(
		root,
		PickupVisual.box(Vector3(0.6, 0.1, 0.07)),
		&"pale_wood",
		Vector3(-0.35, -0.01, 0),
		Vector3(0, 0, -0.08)
	)
	PickupVisual.add(
		root, PickupVisual.box(Vector3(0.03, 0.03, 0.12)), &"iron", Vector3(-0.08, 0.06, 0.07), FLAT
	)


static func _pot(root: Node3D, at: Vector3) -> void:
	var round_pot: SphereMesh = SphereMesh.new()
	round_pot.radius = 0.075
	round_pot.height = 0.13
	PickupVisual.add(root, round_pot, &"clay", at, FLAT)
	PickupVisual.add(
		root, PickupVisual.cylinder(0.04, 0.03), &"limewash", at + Vector3(0, 0.07, 0), FLAT
	)


static func _ward_bucket(root: Node3D, glow: StringName) -> void:
	PickupVisual.add(root, PickupVisual.cylinder(0.2, 0.36), &"grey_wood", FLAT, FLAT)
	PickupVisual.add(
		root, PickupVisual.cylinder(0.18, 0.02), &"limewash", Vector3(0, 0.17, 0), FLAT
	)
	PickupVisual.add(root, PickupVisual.cylinder(0.205, 0.05), glow, Vector3(0, 0.02, 0), FLAT)
	PickupVisual.add(
		root,
		PickupVisual.box(Vector3(0.05, 0.6, 0.05)),
		&"pale_wood",
		Vector3(0.05, 0.3, 0),
		Vector3(0, 0, 0.35)
	)
