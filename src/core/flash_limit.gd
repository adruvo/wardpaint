class_name FlashLimit
extends RefCounted
## Flash reduction (docs/gdd.md "Accessibility and comfort"): when on, every short bright
## light (muzzle flashes, bursts, a ward going live, later the bludička's flash) is capped
## and flash sprites are dimmed. Set by Settings; views ask here.

## Highest energy a flash light may have with the reduction on.
const LIGHT_CAP: float = 1.5
## Share of a flash sprite's brightness kept with the reduction on.
const SPRITE_SHARE: float = 0.45

static var on: bool = false


static func light(energy: float) -> float:
	return minf(energy, LIGHT_CAP) if on else energy


static func sprite(color: Color) -> Color:
	if not on:
		return color
	return Color(color.r * SPRITE_SHARE, color.g * SPRITE_SHARE, color.b * SPRITE_SHARE, color.a)
