class_name Matter
extends RefCounted
## What a surface or a creature is made of: picks hit sounds, impact effects, footsteps.

## LIGHT (the bludička) and ASH (the striga) have values of their own, apart from the rest,
## so a kind added later never changes what a stored content file means.
enum Kind { NONE, SNOW, WOOD, STONE, STRAW, FUR, ICE, LIGHT = 16, ASH = 17 }
