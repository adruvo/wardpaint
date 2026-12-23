class_name ViewModelMaterials
extends RefCounted
## Swaps the imported materials of a view model for the view model shader, keeping the
## textures and numbers of the original. The material named "skin" gets the shader's skin
## light (subsurface warmth and red edges).

const SHADER: Shader = preload("res://assets/shaders/view_model.gdshader")
## The view model's own vertical field of view, the same for every weapon, whatever FOV
## the player picks for the world.
const VERTICAL_FOV: float = 60.0


static func apply(root: Node) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = node
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_instance.layers = 1 << 1
		var mesh: Mesh = mesh_instance.mesh
		if mesh == null:
			continue
		for surface: int in mesh.get_surface_count():
			var source: Material = mesh_instance.get_active_material(surface)
			mesh_instance.set_surface_override_material(surface, to_view_model(source))


static func to_view_model(source: Material) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"vertical_fov", VERTICAL_FOV)
	if source is BaseMaterial3D:
		var base: BaseMaterial3D = source
		material.set_shader_parameter(&"albedo_color", base.albedo_color)
		material.set_shader_parameter(&"roughness", base.roughness)
		material.set_shader_parameter(&"metallic", base.metallic)
		if base.albedo_texture != null:
			material.set_shader_parameter(&"albedo_texture", base.albedo_texture)
		if base.roughness_texture != null:
			material.set_shader_parameter(&"roughness_texture", base.roughness_texture)
		if base.metallic_texture != null:
			material.set_shader_parameter(&"metallic_texture", base.metallic_texture)
		if base.normal_enabled and base.normal_texture != null:
			material.set_shader_parameter(&"normal_texture", base.normal_texture)
			material.set_shader_parameter(&"use_normal", true)
			material.set_shader_parameter(&"normal_scale", base.normal_scale)
		if base.resource_name == "skin":
			material.set_shader_parameter(&"skin", 1.0)
		if base.emission_enabled:
			material.set_shader_parameter(
				&"emission", base.emission * base.emission_energy_multiplier
			)
	return material
