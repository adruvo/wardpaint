class_name CreatureShotLooks
extends RefCounted
## What the creatures' shots look like in flight: the bludička's spark is a small ball of
## its cold light with a trail of motes; the striga's curse bolt a violet blob, longer than
## wide, trailing violet. Each carries a small light of its colour, so it is seen coming in
## the dark (docs/gdd.md: every projectile is slower than the player, and visible).

const CURSE: Color = Color("9d7bd8")


static func make(look: StringName) -> Node3D:
	var root: Node3D = Node3D.new()
	var color: Color = Palette.role(Palette.Role.WISP) if look == &"spark" else CURSE
	var size: float = 0.13 if look == &"spark" else 0.2
	var stretch: float = 1.0 if look == &"spark" else 1.8
	var core: MeshInstance3D = MeshInstance3D.new()
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = size
	ball.height = size * 2.0 * stretch
	ball.radial_segments = 12
	ball.rings = 6
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(color.r * 2.5, color.g * 2.5, color.b * 2.5)
	ball.material = glow
	core.mesh = ball
	core.rotation.x = PI * 0.5
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = color
	light.light_energy = 0.9
	light.omni_range = 3.5
	root.add_child(light)
	root.add_child(_trail(color, size))
	return root


static func _trail(color: Color, size: float) -> GPUParticles3D:
	var trail: GPUParticles3D = GPUParticles3D.new()
	trail.amount = 24
	trail.lifetime = 0.45
	trail.local_coords = false
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process.gravity = Vector3(0.0, 0.3, 0.0)
	process.spread = 180.0
	process.initial_velocity_min = 0.1
	process.initial_velocity_max = 0.4
	process.scale_min = 0.5
	process.scale_max = 1.0
	var ramp: Gradient = Gradient.new()
	ramp.set_color(0, Color(color, 0.9))
	ramp.set_color(1, Color(color, 0.0))
	var ramp_texture: GradientTexture1D = GradientTexture1D.new()
	ramp_texture.gradient = ramp
	process.color_ramp = ramp_texture
	trail.process_material = process
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(size * 1.6, size * 1.6)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = load(ParticleKit.FX + "soft_dot.png")
	quad.material = material
	trail.draw_pass_1 = quad
	return trail
