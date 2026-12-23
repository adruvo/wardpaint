class_name Palette
extends RefCounted
## Colors used by code (theme builder, custom drawing), taken from docs/art-bible.md:
## night sky, indigo panels, limewash text, lantern accent. After a change run
## tools/build_theme.cmd to regenerate the theme resource.

## Colours that carry meaning and change with the colour-safe palette (art bible
## "Palette"): folk red (danger, health, damage arcs) and the wisp's cold glow.
enum Role { DANGER, WISP, POSITIVE }

const BACKGROUND_DEEP: Color = Color("0b0f1a")
const BACKGROUND: Color = Color("111727")
const BACKGROUND_GLOW: Color = Color("1a2540")
const SURFACE: Color = Color("182038")
const SURFACE_RAISED: Color = Color("223058")
const SURFACE_HOVER: Color = Color("2e3f7a")
const OUTLINE: Color = Color("3a4a80")
const OUTLINE_BRIGHT: Color = Color("6f82b8")
const TEXT: Color = Color("f2eee3")
const TEXT_DIM: Color = Color("aeb8c6")
const ACCENT: Color = Color("ffb35c")
const ACCENT_BRIGHT: Color = Color("ffc98a")
const ACCENT_TEXT: Color = Color("1e1612")

const ROLES: Dictionary[Role, Array] = {
	Role.DANGER: [Color("d9454d"), Color("e08a1e")],
	Role.WISP: [Color("7ff2d0"), Color("4cc9f0")],
	Role.POSITIVE: [Color("5fd38d"), Color("4cc9f0")],
}
## Glow colours from content closer than this to a role's normal colour follow the role.
const GLOW_MATCH: float = 0.12

## Set by Settings. When on, meaning is never carried by red against green.
static var color_safe: bool = false


## The one lookup for a colour with a meaning: HUD, damage arcs, creature and projectile
## glows all ask here, so the colour-safe palette reaches every one of them.
static func role(which: Role) -> Color:
	var pair: Array = ROLES[which]
	var chosen: Color = pair[1] if color_safe else pair[0]
	return chosen


## A glow colour from content (a creature's eyes, a projectile, a ward): folk red and wisp
## shades swap to the safe pair, every other colour stays. Brightness above 1 is kept.
static func glow(color: Color) -> Color:
	if not color_safe:
		return color
	var peak: float = maxf(maxf(color.r, color.g), maxf(color.b, 1.0))
	var plain: Color = Color(color.r / peak, color.g / peak, color.b / peak)
	for which: Role in [Role.DANGER, Role.WISP]:
		var pair: Array = ROLES[which]
		var normal: Color = pair[0]
		var distance: float = (
			Vector3(plain.r - normal.r, plain.g - normal.g, plain.b - normal.b).length()
		)
		if distance < GLOW_MATCH * 3.0:
			var safe: Color = pair[1]
			return Color(safe.r * peak, safe.g * peak, safe.b * peak, color.a)
	return color


static func positive() -> Color:
	return role(Role.POSITIVE)


static func negative() -> Color:
	return role(Role.DANGER)


static func pickup() -> Color:
	return role(Role.WISP)
