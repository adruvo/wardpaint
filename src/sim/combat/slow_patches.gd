class_name SlowPatches
extends RefCounted
## Patches on the ground that slow the player for a while: where a striga's curse bolt
## lands it leaves one for 2 s (docs/gdd.md, "Creatures"). The slowest patch the player
## stands in wins; patches never stack.

## A patch reaches this far above and below its centre (a bolt on a roof edge does not
## slow a player in the yard below).
const REACH_UP: float = 2.0


class Patch:
	extends RefCounted
	var position: Vector3 = Vector3.ZERO
	var radius: float = 1.0
	var slow: float = 1.0
	var seconds: float = 0.0
	var left: float = 0.0


var patches: Array[Patch] = []


## Leaves the patch of a creature shot where it landed. Returns it, or null when the shot
## leaves none.
func leave(def: ProjectileDef, point: Vector3) -> Patch:
	if def.patch_seconds <= 0.0 or def.patch_radius <= 0.0:
		return null
	var patch: Patch = Patch.new()
	patch.position = point
	patch.radius = def.patch_radius
	patch.slow = def.patch_slow
	patch.seconds = def.patch_seconds
	patch.left = def.patch_seconds
	patches.append(patch)
	return patch


func step(dt: float) -> void:
	for patch: Patch in patches:
		patch.left -= dt
	patches = patches.filter(func(patch: Patch) -> bool: return patch.left > 0.0)


## Share of their speed a player standing at the point keeps (1 outside every patch).
func factor_at(point: Vector3) -> float:
	var factor: float = 1.0
	for patch: Patch in patches:
		var offset: Vector3 = point - patch.position
		if absf(offset.y) > REACH_UP:
			continue
		if Vector2(offset.x, offset.z).length() <= patch.radius:
			factor = minf(factor, patch.slow)
	return factor


func clear() -> void:
	patches.clear()
