class_name FootprintTrail
extends RefCounted
## Tracks pressed into the snow along a line, the story of who walked here before the
## player (gdd "Premise": footprints in the snow): the painter's boots, a wolf's paws in
## single file, the long drag marks of a bubák's straw, or the two runner grooves of a
## sledge hauled to the woodyard. One mesh per trail, with a print texture drawn by code
## once per kind.
##
## Layout entry ("trails"): id, kind ("boots", "wolf", "drag", "sledge"), points
## [[x, z], ...], seed.

const LIFT: float = 0.025
## Stride, print size (width, length), the side offset of left and right feet and how much
## each print wanders off the line (a sledge's runners run true).
const KINDS: Dictionary[String, Array] = {
	"boots": [0.72, Vector2(0.16, 0.32), 0.13, 1.0],
	"wolf": [0.62, Vector2(0.11, 0.13), 0.04, 1.0],
	"drag": [1.1, Vector2(0.22, 0.95), 0.2, 1.0],
	"sledge": [0.8, Vector2(1.15, 0.86), 0.0, 0.0],
}
const COLOR: Color = Color(0.36, 0.43, 0.58, 0.85)

static var _textures: Dictionary[String, ImageTexture] = {}
static var _materials: Dictionary[String, StandardMaterial3D] = {}


static func build(entry: Dictionary, terrain: Terrain) -> Node3D:
	var kind: String = LevelData.text(entry, "kind", "boots")
	if not KINDS.has(kind):
		push_error("Unknown trail kind %s" % kind)
		kind = "boots"
	var shape: Array = KINDS[kind]
	var stride: float = shape[0]
	var size: Vector2 = shape[1]
	var side: float = shape[2]
	var wander: float = shape[3]
	var points: PackedVector3Array = LevelData.points(entry, "points")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(LevelData.num(entry, "seed", 1.0))
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step: int = 0
	for index: int in points.size() - 1:
		var a: Vector3 = points[index]
		var b: Vector3 = points[index + 1]
		var length: float = a.distance_to(b)
		var forward: Vector3 = (b - a).normalized()
		var right: Vector3 = forward.cross(Vector3.UP).normalized()
		var travelled: float = 0.0
		while travelled < length:
			var foot: float = 1.0 if step % 2 == 0 else -1.0
			var at: Vector3 = a + forward * travelled + right * side * foot
			at += right * rng.randf_range(-0.03, 0.03) * wander
			var turn: float = (rng.randf_range(-0.12, 0.12) + foot * 0.06) * wander
			_print(st, terrain, at, forward.rotated(Vector3.UP, turn), size, foot)
			travelled += stride * rng.randf_range(0.92, 1.08)
			step += 1
	var mesh: ArrayMesh = st.commit()
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = LevelData.text(entry, "id", "trail")
	instance.mesh = mesh
	instance.material_override = _material(kind)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


## One print: a quad on the snow following the ground, the texture mirrored for the left
## foot.
static func _print(
	st: SurfaceTool, terrain: Terrain, at: Vector3, forward: Vector3, size: Vector2, foot: float
) -> void:
	var right: Vector3 = forward.cross(Vector3.UP).normalized() * size.x * 0.5
	var ahead: Vector3 = forward * size.y * 0.5
	var corners: Array[Vector3] = [
		at - right - ahead, at + right - ahead, at + right + ahead, at - right + ahead
	]
	var u_left: float = 0.0 if foot > 0.0 else 1.0
	var uvs: Array[Vector2] = [
		Vector2(u_left, 1.0),
		Vector2(1.0 - u_left, 1.0),
		Vector2(1.0 - u_left, 0.0),
		Vector2(u_left, 0.0)
	]
	var placed: Array[Vector3] = []
	for corner: Vector3 in corners:
		placed.append(Vector3(corner.x, terrain.height_at(corner.x, corner.z) + LIFT, corner.z))
	for index: int in [0, 2, 1, 0, 3, 2]:
		st.set_normal(Vector3.UP)
		st.set_uv(uvs[index])
		st.add_vertex(placed[index])


static func _material(kind: String) -> StandardMaterial3D:
	if _materials.has(kind):
		return _materials[kind]
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = COLOR
	material.albedo_texture = texture(kind)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	material.roughness = 1.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_materials[kind] = material
	return material


## The print shape as a white mask on transparent, 64 x 128 pixels, toe at the top.
static func texture(kind: String) -> ImageTexture:
	if _textures.has(kind):
		return _textures[kind]
	var width: int = 64
	var height: int = 128
	var image: Image = Image.create(width, height, true, Image.FORMAT_RGBA8)
	for y: int in height:
		for x: int in width:
			var p: Vector2 = Vector2((x + 0.5) / width, (y + 0.5) / height)
			var depth: float = _depth(kind, p)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, depth))
	image.generate_mipmaps()
	var result: ImageTexture = ImageTexture.create_from_image(image)
	_textures[kind] = result
	return result


## How deep the print is at a point of its square (0 untouched snow, 1 the deepest).
static func _depth(kind: String, p: Vector2) -> float:
	match kind:
		"wolf":
			var pad: float = _blob(p, Vector2(0.5, 0.62), Vector2(0.26, 0.2))
			for toe: Vector2 in [
				Vector2(0.3, 0.3), Vector2(0.44, 0.2), Vector2(0.58, 0.2), Vector2(0.72, 0.3)
			]:
				pad = maxf(pad, _blob(p, toe, Vector2(0.09, 0.08)))
			return pad
		"drag":
			var streaks: float = 0.0
			for line: float in [0.2, 0.38, 0.55, 0.72, 0.86]:
				var wobble: float = sin(p.y * 9.0 + line * 20.0) * 0.03
				var across: float = absf(p.x - line - wobble) / 0.05
				streaks = maxf(streaks, (1.0 - clampf(across, 0.0, 1.0)) * (0.5 + 0.5 * line))
			return streaks * smoothstep(0.0, 0.15, p.y) * (1.0 - smoothstep(0.7, 1.0, p.y))
		"sledge":
			var groove: float = 0.0
			for line: float in [0.1, 0.9]:
				var across: float = absf(p.x - line) / 0.045
				groove = maxf(groove, 1.0 - smoothstep(0.4, 1.0, across))
			var steps: float = _blob(p, Vector2(0.5, 0.5), Vector2(0.09, 0.12)) * 0.55
			return maxf(groove * 0.6, steps)
	var sole: float = _blob(p, Vector2(0.5, 0.32), Vector2(0.36, 0.27))
	var heel: float = _blob(p, Vector2(0.5, 0.78), Vector2(0.3, 0.17))
	var tread: float = 1.0 if fposmod(p.y * 9.0, 1.0) > 0.5 else 0.75
	return maxf(sole, heel) * tread


## A soft ellipse: 1 inside, falling to 0 over its rim.
static func _blob(p: Vector2, centre: Vector2, radius: Vector2) -> float:
	var d: float = ((p - centre) / radius).length()
	return 1.0 - smoothstep(0.75, 1.0, d)
