class_name Palette
extends RefCounted
## Colors used by code (theme builder, custom drawing), taken from docs/art-bible.md:
## night sky, indigo panels, limewash text, lantern accent. After a change run
## tools/build_theme.cmd to regenerate the theme resource.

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

## Set by Settings. When on, meaning is never carried by red against green.
static var color_safe: bool = false


static func positive() -> Color:
	return Color("4cc9f0") if color_safe else Color("5fd38d")


static func negative() -> Color:
	return Color("e08a1e") if color_safe else Color("d9454d")


static func pickup() -> Color:
	return Color("4cc9f0") if color_safe else Color("7ff2d0")


## The bludička's cold light: the same spirit mint as pickups, so the colour-safe swap
## covers both.
static func wisp() -> Color:
	return pickup()
