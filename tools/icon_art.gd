extends RefCounted
## The picture on the app icon: the star ward painted in limewash on a dark log wall, with a
## warm lantern glow behind it (docs/art-bible.md). tools/build_icon.gd turns it into files.
## The subject stays inside the middle 60 percent of the layer: launchers cut the rest away.

const TIMBER_BLACK: Color = Color("1e1612")
const TIMBER: Color = Color("3a2a1f")
const LIMEWASH: Color = Color("f2eee3")
const LANTERN: Color = Color("ffb35c")
const LOGS: int = 9


func background(size: int) -> Node:
	var art: Control = Control.new()
	art.size = Vector2(size, size)
	art.draw.connect(_draw_wall.bind(art, float(size)))
	return art


func foreground(size: int) -> Node:
	var art: Control = Control.new()
	art.size = Vector2(size, size)
	art.draw.connect(_draw_star.bind(art, float(size)))
	return art


## Horizontal logs with dark joints and a lantern glow in the middle.
static func _draw_wall(art: Control, size: float) -> void:
	art.draw_rect(Rect2(0.0, 0.0, size, size), TIMBER_BLACK)
	var log_height: float = size / float(LOGS)
	for index: int in LOGS:
		var top: float = float(index) * log_height
		var shade: float = 0.75 + 0.25 * sin(float(index) * 1.7)
		var log_rect: Rect2 = Rect2(0.0, top + log_height * 0.08, size, log_height * 0.84)
		art.draw_rect(log_rect, TIMBER.darkened(1.0 - shade))
	var middle: Vector2 = Vector2(size, size) * 0.5
	for ring: int in 24:
		var part: float = float(ring) / 24.0
		art.draw_circle(middle, size * (0.5 - 0.42 * part), Color(LANTERN, 0.03 * part))


## Eight-point star from two squares, with a hollow centre and a dot in every notch, as
## painted wards look in the game.
static func _draw_star(art: Control, size: float) -> void:
	var middle: Vector2 = Vector2(size, size) * 0.5
	var outer: float = size * 0.24
	for turn: int in 2:
		art.draw_colored_polygon(_square(middle, outer, PI * 0.25 * float(turn)), LIMEWASH)
	art.draw_colored_polygon(_eight_star(middle, outer * 0.62, outer * 0.38), TIMBER_BLACK)
	art.draw_circle(middle, outer * 0.16, LIMEWASH, true, -1.0, true)
	for notch: int in 8:
		var direction: Vector2 = Vector2.from_angle(PI * 0.125 + PI * 0.25 * float(notch))
		art.draw_circle(middle + direction * outer * 1.05, outer * 0.07, LIMEWASH, true, -1.0, true)


static func _square(middle: Vector2, radius: float, angle: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for corner: int in 4:
		points.append(middle + Vector2.from_angle(angle + PI * 0.5 * float(corner)) * radius)
	return points


static func _eight_star(middle: Vector2, tip: float, notch: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in 16:
		var radius: float = tip if index % 2 == 0 else notch
		points.append(middle + Vector2.from_angle(PI * 0.125 * float(index)) * radius)
	return points
