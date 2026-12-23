class_name Matter
extends RefCounted
## What a surface or a creature is made of: picks hit sounds, impact effects, footsteps.

## Content stores the numbers: kinds added after the first set have fixed values of their
## own so lists merged from several branches never renumber them.
enum Kind { NONE, SNOW, WOOD, STONE, STRAW, FUR, ICE, LIGHT = 16, ASH = 17, HAIR = 20, WATER = 21 }
