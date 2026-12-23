class_name FieldProps
extends RefCounted
## Things that lie or stand in the open snow, built into PropParts: the haystack (a stack of
## hanging straw tufts round a pole, roped, with a snow cap and a drift at its foot), a
## stack of felled trunks on chocks ("logs"), a scatter of fallen fir branches ("branches")
## the chips round a chopping block ("chips") and the carved crossroads signpost with its
## arrow boards ("signpost").

const TUFTS: int = 22


## Builds the kind into the parts; false when the kind is not one of these.
static func add(kind: String, entry: Dictionary, parts: PropParts) -> bool:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(LevelData.num(entry, "seed", 1.0))
	match kind:
		"haystack":
			_haystack(parts, rng)
		"logs":
			_logs(parts, rng, LevelData.num(entry, "length", 4.5))
		"branches":
			_branches(parts, rng, int(LevelData.num(entry, "count", 7.0)))
		"chips":
			_chips(parts, rng)
		"signpost":
			SignpostMesh.build(parts, entry)
		_:
			return false
	return true


## A Slovak stack: tiers of straw tufts that hang over each other like thatch, a darker
## weathered skin low down, two rope bands, a ragged snow cap, the pole through the top
## and three props leaning against it, and the drift the wind built round its foot.
static func _haystack(parts: PropParts, rng: RandomNumberGenerator) -> void:
	var straw: SurfaceTool = parts.tool(&"straw")
	var core: Array[Vector2] = [
		Vector2(1.25, 0.0),
		Vector2(1.5, 0.6),
		Vector2(1.45, 1.4),
		Vector2(1.15, 2.2),
		Vector2(0.7, 2.85),
		Vector2(0.2, 3.3),
		Vector2(0.0, 3.4),
	]
	PropParts.lathe(straw, Vector3.ZERO, core, 18, 0.06)
	# Tiers from the top down, so each lower tier hangs over the top of the one beneath.
	var tiers: Array[Vector4] = [
		Vector4(0.55, 3.15, 1.0, 2.45),
		Vector4(1.05, 2.6, 1.38, 1.75),
		Vector4(1.38, 1.95, 1.6, 1.05),
		Vector4(1.55, 1.25, 1.62, 0.12),
	]
	for tier: Vector4 in tiers:
		_tufts(straw, rng, tier)
	var rope: SurfaceTool = parts.tool(&"wood_grey")
	for band: Vector2 in [Vector2(1.47, 1.5), Vector2(1.18, 2.25)]:
		_ring(rope, band.x, band.y, 0.025)
	var snow: SurfaceTool = parts.tool(&"fir_snow")
	var lean: Vector3 = Vector3(rng.randf_range(-0.04, 0.04), 0.0, rng.randf_range(-0.04, 0.04))
	var cap: Array[Vector2] = [
		Vector2(1.08, 2.42), Vector2(0.86, 2.75), Vector2(0.5, 3.15), Vector2(0.0, 3.5)
	]
	PropParts.lathe(snow, lean, cap, 18, 0.14)
	var foot: Array[Vector2] = [
		Vector2(2.3, -0.05), Vector2(1.9, 0.12), Vector2(1.6, 0.26), Vector2(1.45, 0.3)
	]
	PropParts.lathe(snow, Vector3.ZERO, foot, 18, 0.18)
	var wood: SurfaceTool = parts.tool(&"wood")
	MeshKit.log_piece(
		wood, Vector3(0, 2.9, 0), lean * 6.0 + Vector3.UP * 4.2, 0.05, 0.0, 0.0, 0, Vector3.UP
	)
	for index: int in 3:
		var angle: float = TAU * index / 3.0 + rng.randf() * 0.6
		var ground: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * 2.15
		var rest: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * 1.3 + Vector3.UP * 1.85
		MeshKit.log_piece(wood, ground, rest, 0.045, 0.0, 0.0, 0, Vector3.UP)
	parts.size = Vector3(2.8, 2.8, 2.8)
	parts.matter = Matter.Kind.STRAW


## One tier of tufts: cards that start on a ring (x radius at y) and hang out and down to
## a ring (z radius at w), each a little different in length and lean, ragged at the end.
static func _tufts(st: SurfaceTool, rng: RandomNumberGenerator, tier: Vector4) -> void:
	var shift: float = rng.randf() * TAU
	for index: int in TUFTS:
		var a: float = shift + TAU * (index - 0.15) / TUFTS
		var b: float = shift + TAU * (index + 1.15) / TUFTS
		var drop: float = rng.randf_range(-0.12, 0.08)
		var flare: float = rng.randf_range(0.0, 0.1)
		var top_a: Vector3 = Vector3(cos(a), 0.0, sin(a)) * tier.x + Vector3.UP * tier.y
		var top_b: Vector3 = Vector3(cos(b), 0.0, sin(b)) * tier.x + Vector3.UP * tier.y
		var low_a: Vector3 = (
			Vector3(cos(a), 0.0, sin(a)) * (tier.z + flare) + Vector3.UP * (tier.w + drop)
		)
		var low_b: Vector3 = (
			Vector3(cos(b), 0.0, sin(b)) * (tier.z + flare)
			+ Vector3.UP * (tier.w + drop + rng.randf_range(-0.08, 0.08))
		)
		var width: float = top_a.distance_to(top_b)
		var corners: Array[Vector3] = [top_a, top_b, low_b, low_a]
		var uvs: Array[Vector2] = [
			Vector2(index * width, top_a.y),
			Vector2((index + 1) * width, top_b.y),
			Vector2((index + 1) * width, low_b.y),
			Vector2(index * width, low_a.y),
		]
		var normal: Vector3 = (top_b - top_a).cross(low_a - top_a).normalized()
		for corner: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal(normal)
			st.set_uv(uvs[corner])
			st.set_uv2(Vector2.ZERO)
			st.add_vertex(corners[corner])


## A horizontal ring of rope or snow round the y axis.
static func _ring(st: SurfaceTool, radius: float, height: float, thickness: float) -> void:
	var sides: int = 18
	for index: int in sides:
		var a: float = TAU * index / sides
		var b: float = TAU * (index + 1) / sides
		MeshKit.log_piece(
			st,
			Vector3(cos(a) * radius, height, sin(a) * radius),
			Vector3(cos(b) * radius, height, sin(b) * radius),
			thickness,
			0.0,
			0.0,
			0,
			Vector3.UP
		)


## Felled trunks stacked three rows high on two cross chocks, held by stakes, pale cut ends
## facing out, snow on everything that looks up (the wood shader).
static func _logs(parts: PropParts, rng: RandomNumberGenerator, length: float) -> void:
	var wood: SurfaceTool = parts.tool(&"wood")
	var ends: SurfaceTool = parts.tool(&"wood_pale")
	var half: float = length * 0.5
	for x: float in [-half * 0.55, half * 0.55]:
		MeshKit.log_piece(
			wood, Vector3(x, 0.12, -1.2), Vector3(x, 0.12, 1.2), 0.12, 0.0, 0.0, 0, Vector3.UP
		)
	var rows: Array[int] = [4, 3, 2]
	var radius: float = 0.24
	for row: int in rows.size():
		var count: int = rows[row]
		for index: int in count:
			var z: float = (index - (count - 1) * 0.5) * radius * 2.02
			var y: float = 0.24 + radius + row * radius * 1.72
			var r: float = radius * rng.randf_range(0.82, 1.0)
			var skew: float = rng.randf_range(-0.25, 0.25)
			var a: Vector3 = Vector3(-half + skew, y, z)
			var b: Vector3 = Vector3(half + skew + rng.randf_range(-0.2, 0.2), y, z)
			MeshKit.log_piece(wood, a, b, r, 0.0, 0.0, 0, Vector3.UP)
			for end: Vector3 in [a + Vector3.LEFT * 0.01, b + Vector3.RIGHT * 0.01]:
				MeshKit.log_piece(
					ends, end, end + Vector3.RIGHT * 0.005, r * 0.92, 0.0, 0.0, 0, Vector3.UP
				)
	for side: float in [-1.0, 1.0]:
		for x: float in [-half * 0.55, half * 0.55]:
			var foot: Vector3 = Vector3(x, -0.2, side * 1.05)
			MeshKit.log_piece(
				wood, foot, foot + Vector3(0.0, 1.5, side * 0.12), 0.06, 0.0, 0.0, 0, Vector3.UP
			)
	parts.size = Vector3(length + 0.4, 1.35, 2.2)


## Fir boughs that the snow brought down: a grey stem with side twigs, each twig a dark
## spray of needles lying flat with a dusting of snow on it, scattered at odd angles.
## Nothing to collide with.
static func _branches(parts: PropParts, rng: RandomNumberGenerator, count: int) -> void:
	var wood: SurfaceTool = parts.tool(&"wood_grey")
	var needles: SurfaceTool = parts.tool(&"fir")
	var snow: SurfaceTool = parts.tool(&"fir_snow")
	for index: int in count:
		var at: Vector3 = Vector3(rng.randf_range(-2.0, 2.0), 0.05, rng.randf_range(-2.0, 2.0))
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
		var length: float = rng.randf_range(0.8, 1.7)
		var end: Vector3 = at + way * length + Vector3.UP * rng.randf_range(0.0, 0.06)
		MeshKit.log_piece(wood, at, end, 0.022, 0.0, 0.0, 0, Vector3.UP)
		_spray(needles, snow, end - way * length * 0.25, way, length * 0.4, rng)
		var side: Vector3 = way.cross(Vector3.UP)
		for twig: int in 6:
			var root: Vector3 = at.lerp(end, 0.2 + twig * 0.12)
			var flip: float = 1.0 if twig % 2 == 0 else -1.0
			var out: Vector3 = (side * flip * 0.8 + way * 0.6).normalized()
			var reach: float = length * rng.randf_range(0.22, 0.34) * (1.0 - twig * 0.08)
			MeshKit.log_piece(wood, root, root + out * reach, 0.01, 0.0, 0.0, 0, Vector3.UP)
			_spray(needles, snow, root + out * reach * 0.5, out, reach, rng)
	parts.size = Vector3.ZERO


## A flat spray of needles along a twig: a long leaf shape with a raised middle, drawn from
## both sides, and a smaller patch of snow resting on it.
static func _spray(
	needles: SurfaceTool,
	snow: SurfaceTool,
	centre: Vector3,
	way: Vector3,
	length: float,
	rng: RandomNumberGenerator
) -> void:
	var side: Vector3 = way.cross(Vector3.UP).normalized()
	var width: float = length * rng.randf_range(0.45, 0.6)
	var half: Vector3 = way * length * 0.55
	var rib: Vector3 = centre + Vector3.UP * 0.025
	var leaf: Array[Vector3] = [
		centre - half, centre + side * width * 0.5, centre + half, centre - side * width * 0.5
	]
	_leaf(needles, leaf, rib)
	var dust: Array[Vector3] = []
	for point: Vector3 in leaf:
		dust.append(centre + (point - centre) * 0.55 + Vector3.UP * 0.03 + way * 0.02)
	_leaf(snow, dust, rib + Vector3.UP * 0.01)


## Four rim points round a raised middle, as four triangles seen from above and below.
static func _leaf(st: SurfaceTool, rim: Array[Vector3], middle: Vector3) -> void:
	for index: int in 4:
		var a: Vector3 = rim[index]
		var b: Vector3 = rim[(index + 1) % 4]
		for face: Array in [[middle, b, a], [middle, a, b]]:
			var p0: Vector3 = face[0]
			var p1: Vector3 = face[1]
			var p2: Vector3 = face[2]
			MeshKit.triangle(
				st,
				[p0, p1, p2] as Array[Vector3],
				[Vector2(0.5, 0.5), Vector2(1, 0), Vector2(0, 0)] as Array[Vector2],
				0,
				0.0
			)


## Pale chips and split slivers round a chopping block, thicker near it: somebody split
## wood here before the night came.
static func _chips(parts: PropParts, rng: RandomNumberGenerator) -> void:
	var st: SurfaceTool = parts.tool(&"wood_pale")
	for index: int in 46:
		var reach: float = pow(rng.randf(), 0.7) * 1.8 + 0.35
		var angle: float = rng.randf() * TAU
		var at: Vector3 = Vector3(cos(angle) * reach, 0.015, sin(angle) * reach)
		var tilt: Basis = (
			Basis(Vector3.UP, rng.randf() * TAU)
			* Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
		)
		var size: Vector3 = Vector3(
			rng.randf_range(0.04, 0.11), rng.randf_range(0.012, 0.025), rng.randf_range(0.02, 0.05)
		)
		if index % 7 == 0:
			size = Vector3(0.05, 0.04, rng.randf_range(0.25, 0.4))
		MeshKit.box(st, Transform3D(tilt, at), size)
	parts.size = Vector3.ZERO
