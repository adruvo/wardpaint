class_name ViewModelLight
extends RefCounted
## A soft key light that falls only on the view model (render layer 2), from above left of
## the eye, so the hands and the gun keep their shape and their engraving in the darkest
## yard. It never lights the world.

const COLOR: Color = Color("d6dcea")
const ENERGY: float = 0.55
const VIEW_MODEL_LAYER: int = 1 << 1


static func make() -> DirectionalLight3D:
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.name = "ViewModelLight"
	light.light_color = COLOR
	light.light_energy = ENERGY
	light.light_cull_mask = VIEW_MODEL_LAYER
	light.shadow_enabled = false
	light.light_specular = 0.6
	light.rotation_degrees = Vector3(-38.0, 28.0, 0.0)
	return light
