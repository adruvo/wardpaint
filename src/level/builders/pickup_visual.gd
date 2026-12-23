class_name PickupVisual
extends RefCounted
## The look of each pickup, built from a few shapes and the shared materials. Readable
## from 10 m by shape and colour: green bundle, warm round cake, pale fleece, white
## bucket, red shell box, iron key, paper sketch, the weapons; the later weapons, their
## ammunition and the ward buckets are in PickupLooks.


static func make(def: PickupDef) -> Node3D:
	var root: Node3D = Node3D.new()
	match def.id:
		&"herb":
			add(root, cylinder(0.12, 0.45), &"herb", Vector3.ZERO, Vector3(0.0, 0.0, 0.3))
			add(
				root,
				cylinder(0.13, 0.05),
				&"cloth_red",
				Vector3(0, -0.05, 0),
				Vector3(0.0, 0.0, 0.3)
			)
		&"honey_cake":
			add(root, cylinder(0.26, 0.14), &"honey", Vector3.ZERO, Vector3.ZERO)
			add(root, cylinder(0.18, 0.06), &"limewash", Vector3(0, 0.09, 0), Vector3.ZERO)
		&"sheepskin":
			add(root, box(Vector3(0.6, 0.16, 0.45)), &"fleece", Vector3.ZERO, Vector3.ZERO)
			add(
				root, box(Vector3(0.62, 0.04, 0.1)), &"cloth_red", Vector3(0, 0.08, 0), Vector3.ZERO
			)
		&"limewash", &"brush":
			add(root, cylinder(0.2, 0.36), &"grey_wood", Vector3.ZERO, Vector3.ZERO)
			add(root, cylinder(0.18, 0.02), &"limewash", Vector3(0, 0.17, 0), Vector3.ZERO)
			if def.id == &"brush":
				add(
					root,
					box(Vector3(0.05, 0.6, 0.05)),
					&"pale_wood",
					Vector3(0.05, 0.3, 0),
					Vector3(0, 0, 0.35)
				)
				add(
					root,
					box(Vector3(0.12, 0.14, 0.08)),
					&"limewash",
					Vector3(-0.04, 0.05, 0),
					Vector3(0, 0, 0.35)
				)
		&"shells":
			add(root, box(Vector3(0.42, 0.2, 0.26)), &"cloth_red", Vector3.ZERO, Vector3.ZERO)
			for index: int in 4:
				add(
					root,
					cylinder(0.035, 0.16),
					&"brass",
					Vector3(-0.12 + index * 0.08, 0.14, 0),
					Vector3.ZERO
				)
		&"iron_key", &"mill_key", &"chapel_key":
			var metal: StringName = &"iron" if def.id == &"iron_key" else &"brass"
			add(root, box(Vector3(0.05, 0.42, 0.05)), metal, Vector3.ZERO, Vector3.ZERO)
			add(root, cylinder(0.1, 0.04), metal, Vector3(0, 0.25, 0), Vector3(PI * 0.5, 0, 0))
			add(root, box(Vector3(0.14, 0.06, 0.04)), metal, Vector3(0.07, -0.16, 0), Vector3.ZERO)
		&"sketch":
			add(root, box(Vector3(0.42, 0.02, 0.3)), &"paper", Vector3.ZERO, Vector3(0.5, 0, 0.1))
		&"axe":
			add(root, box(Vector3(0.06, 0.8, 0.06)), &"pale_wood", Vector3.ZERO, Vector3(0, 0, 0.3))
			add(
				root,
				box(Vector3(0.28, 0.16, 0.04)),
				&"iron",
				Vector3(0.18, 0.3, 0),
				Vector3(0, 0, 0.3)
			)
		&"shotgun":
			add(root, box(Vector3(0.9, 0.06, 0.08)), &"iron", Vector3(0.1, 0.03, 0), Vector3.ZERO)
			add(
				root,
				box(Vector3(0.45, 0.12, 0.07)),
				&"pale_wood",
				Vector3(-0.45, -0.02, 0),
				Vector3(0, 0, -0.15)
			)
		_:
			if not PickupLooks.build(root, def.id):
				push_error("No look for pickup %s" % def.id)
				add(root, box(Vector3(0.3, 0.3, 0.3)), &"limewash", Vector3.ZERO, Vector3.ZERO)
	return root


static func add(root: Node3D, mesh: Mesh, material: StringName, at: Vector3, turn: Vector3) -> void:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	instance.rotation = turn
	match material:
		&"grey_wood":
			instance.material_override = Materials.wood(&"grey")
		&"pale_wood":
			instance.material_override = Materials.wood(&"pale")
		_:
			instance.material_override = Materials.plain(material)
	root.add_child(instance)


static func box(size: Vector3) -> BoxMesh:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return mesh


static func cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	return mesh
