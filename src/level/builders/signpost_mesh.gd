class_name SignpostMesh
extends RefCounted
## The crossroads signpost: a squared post on a stone foot with carved bands, a little
## shingle roof with its snow, a limewashed shrine board with a dark cross and a red stitched
## border under the roof, and arrow boards towards the roads. Every board has a limewash
## stripe with red dots painted along it, iron nails at the post and snow on its top edge;
## a red ribbon hangs from the highest one.
##
## Entry fields: "arrows" (yaws of the boards in degrees, local to the prop; three by
## default).

const HEIGHT: float = 3.0
const BOARD: Vector3 = Vector3(1.05, 0.2, 0.045)


static func build(parts: PropParts, entry: Dictionary) -> void:
	var wood: SurfaceTool = parts.tool(&"wood")
	MeshKit.box(
		parts.tool(&"stone"),
		Transform3D(Basis(Vector3.UP, 0.3), Vector3(0, 0.08, 0)),
		Vector3(0.55, 0.26, 0.55)
	)
	MeshKit.box(
		wood, Transform3D(Basis.IDENTITY, Vector3(0, HEIGHT * 0.5, 0)), Vector3(0.2, HEIGHT, 0.2)
	)
	for y: float in [0.9, 2.3]:
		MeshKit.box(wood, Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), Vector3(0.25, 0.06, 0.25))
	_roof(parts)
	_shrine(parts)
	var yaws: Array = [-35.0, 60.0, 160.0]
	if entry.get("arrows") is Array:
		yaws = entry["arrows"]
	for index: int in yaws.size():
		var yaw: float = LevelData.num({"yaw": yaws[index]}, "yaw", 0.0)
		var basis: Basis = Basis(Vector3.UP, deg_to_rad(yaw))
		_arrow(parts, Transform3D(basis, Vector3(0, 1.95 - index * 0.27, 0)), index == 0)
	parts.size = Vector3(0.3, HEIGHT, 0.3)


static func _roof(parts: PropParts) -> void:
	var wood: SurfaceTool = parts.tool(&"wood_grey")
	var snow: SurfaceTool = parts.tool(&"fir_snow")
	var fall: Vector2 = Vector2(cos(0.75), sin(0.75))
	for side: float in [-1.0, 1.0]:
		var basis: Basis = Basis(Vector3.RIGHT, side * 0.75)
		for row: int in 4:
			var along: float = 0.06 + row * 0.1
			MeshKit.box(
				wood,
				Transform3D(basis, _on_slope(along, 0.0, side, fall)),
				Vector3(0.92 - row * 0.015, 0.03, 0.14)
			)
		MeshKit.box(
			snow, Transform3D(basis, _on_slope(0.22, 0.05, side, fall)), Vector3(0.9, 0.07, 0.42)
		)
		# Barge boards at both gable ends cross over the ridge: the carved horns of the roof.
		for x: float in [-0.47, 0.47]:
			var board: Vector3 = _on_slope(0.14, 0.02, side, fall) + Vector3(x, 0, 0)
			MeshKit.box(wood, Transform3D(basis, board), Vector3(0.035, 0.08, 0.62))
	MeshKit.log_piece(
		snow,
		Vector3(-0.44, HEIGHT + 0.25, 0),
		Vector3(0.44, HEIGHT + 0.25, 0),
		0.06,
		0.0,
		0.0,
		0,
		Vector3.UP
	)


## A point on one roof slope: `along` down the slope from the ridge, `above` off its face.
static func _on_slope(along: float, above: float, side: float, fall: Vector2) -> Vector3:
	return Vector3(
		0.0,
		HEIGHT + 0.22 - along * fall.y + above * fall.x,
		side * (along * fall.x + above * fall.y)
	)


static func _shrine(parts: PropParts) -> void:
	var face: float = 0.115
	MeshKit.box(
		parts.tool(&"limewash"),
		Transform3D(Basis.IDENTITY, Vector3(0, 2.62, face)),
		Vector3(0.34, 0.5, 0.025)
	)
	var red: SurfaceTool = parts.tool(&"cloth_red")
	for y: float in [2.39, 2.85]:
		for index: int in 6:
			MeshKit.box(
				red,
				Transform3D(
					Basis(Vector3.BACK, 0.6), Vector3(-0.135 + index * 0.054, y, face + 0.015)
				),
				Vector3(0.03, 0.03, 0.01)
			)
	var wood: SurfaceTool = parts.tool(&"wood_plain")
	MeshKit.box(
		wood,
		Transform3D(Basis.IDENTITY, Vector3(0, 2.63, face + 0.022)),
		Vector3(0.035, 0.32, 0.02)
	)
	MeshKit.box(
		wood, Transform3D(Basis.IDENTITY, Vector3(0, 2.7, face + 0.022)), Vector3(0.2, 0.035, 0.02)
	)


## One arrow board along local +x from the post, its pointed end a diamond half sunk into
## the board.
static func _arrow(parts: PropParts, place: Transform3D, ribbon: bool) -> void:
	var wood: SurfaceTool = parts.tool(&"wood_plain")
	var reach: float = 0.1 + BOARD.x * 0.5
	MeshKit.box(wood, place * Transform3D(Basis.IDENTITY, Vector3(reach, 0, 0)), BOARD)
	var tip: Basis = Basis(Vector3.BACK, PI * 0.25)
	MeshKit.box(
		wood,
		place * Transform3D(tip, Vector3(0.1 + BOARD.x, 0, 0)),
		Vector3(BOARD.y * 0.71, BOARD.y * 0.71, BOARD.z)
	)
	var paint: SurfaceTool = parts.tool(&"limewash")
	var red: SurfaceTool = parts.tool(&"cloth_red")
	for side: float in [-1.0, 1.0]:
		var face: float = side * (BOARD.z * 0.5 + 0.004)
		MeshKit.box(
			paint,
			place * Transform3D(Basis.IDENTITY, Vector3(reach - 0.04, 0, face)),
			Vector3(BOARD.x * 0.72, 0.05, 0.006)
		)
		for index: int in 4:
			MeshKit.box(
				red,
				place * Transform3D(tip, Vector3(0.36 + index * 0.2, 0, face + side * 0.004)),
				Vector3(0.028, 0.028, 0.006)
			)
	var iron: SurfaceTool = parts.tool(&"iron")
	for y: float in [-0.05, 0.05]:
		MeshKit.box(
			iron,
			place * Transform3D(Basis.IDENTITY, Vector3(0.16, y, BOARD.z * 0.5 + 0.006)),
			Vector3(0.018, 0.018, 0.014)
		)
	MeshKit.box(
		parts.tool(&"fir_snow"),
		place * Transform3D(Basis.IDENTITY, Vector3(reach - 0.05, BOARD.y * 0.5 + 0.02, 0)),
		Vector3(BOARD.x * 0.9, 0.04, BOARD.z + 0.02)
	)
	if not ribbon:
		return
	for index: int in 2:
		var hang: Basis = Basis(Vector3.BACK, 0.12 - index * 0.25)
		MeshKit.box(
			red,
			place * Transform3D(hang, Vector3(BOARD.x - 0.05 + index * 0.05, -0.28, 0.03)),
			Vector3(0.035, 0.42, 0.006)
		)
