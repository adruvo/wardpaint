class_name HudDraw
extends RefCounted
## Shapes the HUD draws itself: the carved wooden tally frame with its painted teeth, the
## limewash bucket, a sheepskin, a key, and a mark for each kind of ammunition.

const TIMBER: Color = Color("2a1d15")
const TIMBER_EDGE: Color = Color("6b4a32")
const LIMEWASH: Color = Color("f2eee3")
const SHADE: Color = Color(0.0, 0.0, 0.0, 0.45)


## A dark carved board with a white band of teeth along its top edge.
static func frame(canvas: CanvasItem, area: Rect2) -> void:
	canvas.draw_rect(area.grow(4.0), SHADE)
	canvas.draw_rect(area, TIMBER)
	canvas.draw_rect(area, TIMBER_EDGE, false, 2.0)
	var notch: float = 10.0
	var count: int = int(area.size.x / (notch * 2.0))
	for index: int in count:
		var x: float = area.position.x + 6.0 + index * notch * 2.0
		var y: float = area.position.y + 4.0
		var points: PackedVector2Array = [
			Vector2(x, y), Vector2(x + notch, y), Vector2(x + notch * 0.5, y + notch * 0.9)
		]
		canvas.draw_colored_polygon(points, LIMEWASH)
	for index: int in count:
		var x: float = area.position.x + 6.0 + index * notch * 2.0 + notch * 0.5
		canvas.draw_circle(Vector2(x + notch, area.end.y - 7.0), 2.2, LIMEWASH)


## The limewash bucket: staves and two hoops, white paint up to the given share.
static func bucket(canvas: CanvasItem, area: Rect2, share: float) -> void:
	var top: float = area.position.y + area.size.y * 0.12
	var inset: float = area.size.x * 0.14
	var body: PackedVector2Array = [
		Vector2(area.position.x, top),
		Vector2(area.end.x, top),
		Vector2(area.end.x - inset, area.end.y),
		Vector2(area.position.x + inset, area.end.y),
	]
	canvas.draw_colored_polygon(body, TIMBER)
	var fill_top: float = lerpf(area.end.y - 4.0, top + 4.0, clampf(share, 0.0, 1.0))
	var fill_inset: float = inset * (area.end.y - fill_top) / (area.end.y - top)
	if share > 0.01:
		var fill: PackedVector2Array = [
			Vector2(area.position.x + inset - fill_inset + 4.0, fill_top),
			Vector2(area.end.x - inset + fill_inset - 4.0, fill_top),
			Vector2(area.end.x - inset - 3.0, area.end.y - 4.0),
			Vector2(area.position.x + inset + 3.0, area.end.y - 4.0),
		]
		canvas.draw_colored_polygon(fill, LIMEWASH)
	body.append(body[0])
	canvas.draw_polyline(body, TIMBER_EDGE, 3.0)
	for hoop: float in [0.3, 0.8]:
		var y: float = lerpf(top, area.end.y, hoop)
		var shift: float = inset * hoop
		canvas.draw_line(
			Vector2(area.position.x + shift, y),
			Vector2(area.end.x - shift, y),
			Color("1a1a1e"),
			3.0
		)
	var handle: Vector2 = Vector2(area.get_center().x, top)
	canvas.draw_arc(handle, area.size.x * 0.5, PI, TAU, 16, Color("3a3a40"), 2.0)


static func sheepskin(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	for index: int in 7:
		var angle: float = TAU * index / 7.0
		canvas.draw_circle(
			center + Vector2(cos(angle), sin(angle)) * size * 0.32, size * 0.24, color
		)
	canvas.draw_circle(center, size * 0.3, color)


static func key(canvas: CanvasItem, origin: Vector2, size: float) -> void:
	canvas.draw_arc(
		origin + Vector2(size * 0.22, size * 0.5), size * 0.18, 0.0, TAU, 16, LIMEWASH, 3.0
	)
	canvas.draw_line(
		origin + Vector2(size * 0.4, size * 0.5), origin + Vector2(size, size * 0.5), LIMEWASH, 3.0
	)
	canvas.draw_line(
		origin + Vector2(size * 0.8, size * 0.5),
		origin + Vector2(size * 0.8, size * 0.72),
		LIMEWASH,
		3.0
	)
	canvas.draw_line(
		origin + Vector2(size * 0.95, size * 0.5),
		origin + Vector2(size * 0.95, size * 0.68),
		LIMEWASH,
		3.0
	)


static func shell(canvas: CanvasItem, origin: Vector2, size: float) -> void:
	canvas.draw_rect(Rect2(origin, Vector2(size * 0.4, size * 0.75)), Color("b3262e"))
	canvas.draw_rect(
		Rect2(origin + Vector2(0, size * 0.75), Vector2(size * 0.4, size * 0.25)), Color("b08a3e")
	)


## The mark of an ammunition kind (AmmoDef.Icon) in a box of the given height.
static func ammo(canvas: CanvasItem, icon: AmmoDef.Icon, origin: Vector2, size: float) -> void:
	match icon:
		AmmoDef.Icon.SHELL:
			shell(canvas, origin, size)
		AmmoDef.Icon.BULLET:
			bullet(canvas, origin, size)
		AmmoDef.Icon.NAIL:
			nail(canvas, origin, size)
		AmmoDef.Icon.POT:
			pot(canvas, origin, size)


## Two brass cartridges with lead noses.
static func bullet(canvas: CanvasItem, origin: Vector2, size: float) -> void:
	for index: int in 2:
		var x: float = origin.x + index * size * 0.24
		var case_top: float = origin.y + size * 0.32
		canvas.draw_rect(
			Rect2(Vector2(x, case_top), Vector2(size * 0.17, size * 0.68)), Color("b08a3e")
		)
		canvas.draw_rect(
			Rect2(
				Vector2(x - size * 0.02, origin.y + size * 0.92), Vector2(size * 0.21, size * 0.08)
			),
			Color("8a6a2c")
		)
		var nose: PackedVector2Array = [
			Vector2(x, case_top),
			Vector2(x + size * 0.17, case_top),
			Vector2(x + size * 0.13, origin.y + size * 0.12),
			Vector2(x + size * 0.085, origin.y + size * 0.04),
			Vector2(x + size * 0.04, origin.y + size * 0.12),
		]
		canvas.draw_colored_polygon(nose, Color("7d7a78"))


## A forged nail, head up, point down.
static func nail(canvas: CanvasItem, origin: Vector2, size: float) -> void:
	var iron: Color = Color("8f8a86")
	canvas.draw_rect(Rect2(origin, Vector2(size * 0.42, size * 0.1)), iron)
	var shank: PackedVector2Array = [
		Vector2(origin.x + size * 0.15, origin.y + size * 0.1),
		Vector2(origin.x + size * 0.27, origin.y + size * 0.1),
		Vector2(origin.x + size * 0.23, origin.y + size * 0.82),
		Vector2(origin.x + size * 0.21, origin.y + size),
		Vector2(origin.x + size * 0.19, origin.y + size * 0.82),
	]
	canvas.draw_colored_polygon(shank, iron)
	canvas.draw_line(
		origin + Vector2(size * 0.17, size * 0.14),
		origin + Vector2(size * 0.2, size * 0.8),
		Color("c8c2bb"),
		1.5
	)


## A round clay pot with salt heaped white in its mouth.
static func pot(canvas: CanvasItem, origin: Vector2, size: float) -> void:
	var middle: Vector2 = origin + Vector2(size * 0.24, size * 0.62)
	canvas.draw_circle(middle, size * 0.3, Color("9a5a34"))
	canvas.draw_circle(middle + Vector2(-size * 0.08, -size * 0.08), size * 0.1, Color("b8784c"))
	canvas.draw_rect(
		Rect2(origin + Vector2(size * 0.1, size * 0.2), Vector2(size * 0.28, size * 0.14)),
		Color("7a4426")
	)
	canvas.draw_circle(origin + Vector2(size * 0.24, size * 0.2), size * 0.12, LIMEWASH)
