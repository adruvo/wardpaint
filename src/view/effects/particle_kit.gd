class_name ParticleKit
extends RefCounted
## Builds the particle systems of the game from a few numbers each: hits on snow, wood,
## straw and fur, the deaths of creatures as material events, smoke, fire. Textures are
## the white shapes of art/textures/build_fx.py, tinted here.

enum Kind {
	SNOW_PUFF,
	SPLINTERS,
	STRAW_BURST,
	FUR_TUFT,
	EMBERS,
	STRAW_DEATH,
	FUR_DEATH,
	MUZZLE_SMOKE,
	FIRE,
	FLAME_LICKS,
	SNOW_FALL,
}

const FX: String = "res://assets/textures/fx/"
const SNOW: Color = Color("dce6f2")
const STRAW: Color = Color("d8b46a")
const FUR: Color = Color("6e6258")
const FROST: Color = Color("cfe2ff")
const WOOD: Color = Color("6b4a32")
const SMOKE: Color = Color(0.32, 0.33, 0.38, 0.55)
const FIRE_CORE: Color = Color("ffe08a")
const EMBER: Color = Color("e2582c")


static func make(kind: Kind) -> GPUParticles3D:
	match kind:
		Kind.SNOW_PUFF:
			return _burst(10, 0.55, "snow_puff.png", SNOW, 0.28, 2.6, 3.0, 0.5)
		Kind.SPLINTERS:
			return _burst(9, 0.6, "splinter.png", WOOD, 0.12, 5.5, 14.0, 0.0)
		Kind.STRAW_BURST:
			return _burst(16, 0.8, "straw.png", STRAW, 0.22, 4.5, 9.0, 0.0)
		Kind.FUR_TUFT:
			return _burst(12, 0.7, "fur.png", FUR.lerp(FROST, 0.3), 0.18, 3.5, 6.0, 0.0)
		Kind.EMBERS:
			return _burst(14, 0.9, "soft_dot.png", EMBER, 0.05, 3.0, -1.5, 0.0, true)
		Kind.STRAW_DEATH:
			return _burst(70, 1.4, "straw.png", STRAW, 0.32, 6.0, 7.0, 0.0)
		Kind.FUR_DEATH:
			return _burst(40, 1.6, "smoke.png", Color(0.16, 0.15, 0.17, 0.85), 0.9, 1.6, -0.6, 0.6)
		Kind.MUZZLE_SMOKE:
			return _burst(5, 1.3, "smoke.png", SMOKE, 0.35, 0.9, -0.4, 0.9)
		Kind.FIRE:
			return _fire(28, 0.75, 0.55)
		Kind.FLAME_LICKS:
			return _fire(70, 0.6, 0.32)
		Kind.SNOW_FALL:
			return _snowfall(900, 30.0)
	return _burst(1, 0.1, "soft_dot.png", Color.WHITE, 0.1, 0.0, 0.0, 0.0)


## One-shot spray: count particles over lifetime seconds, size in metres, speed, gravity,
## growth (0 keeps size, 1 doubles it).
static func _burst(
	count: int,
	lifetime: float,
	texture: String,
	color: Color,
	size: float,
	speed: float,
	gravity: float,
	growth: float,
	glow: bool = false
) -> GPUParticles3D:
	var particles: GPUParticles3D = GPUParticles3D.new()
	particles.amount = count
	particles.lifetime = lifetime
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.emitting = false
	particles.local_coords = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process.direction = Vector3(0.0, 0.0, 1.0)
	process.spread = 70.0
	process.initial_velocity_min = speed * 0.4
	process.initial_velocity_max = speed
	process.gravity = Vector3(0.0, -gravity, 0.0)
	process.damping_min = 1.0
	process.damping_max = 3.0
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.angular_velocity_min = -240.0
	process.angular_velocity_max = 240.0
	process.scale_min = 0.6
	process.scale_max = 1.2
	process.scale_curve = _grow_curve(growth)
	process.color_ramp = _fade_ramp(color)
	particles.process_material = process
	particles.draw_pass_1 = _quad(size, texture, glow)
	return particles


static func _fire(count: int, lifetime: float, size: float) -> GPUParticles3D:
	var particles: GPUParticles3D = GPUParticles3D.new()
	particles.amount = count
	particles.lifetime = lifetime
	particles.emitting = false
	particles.local_coords = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.25
	process.direction = Vector3.UP
	process.spread = 12.0
	process.initial_velocity_min = 0.8
	process.initial_velocity_max = 1.8
	process.gravity = Vector3(0.0, 1.2, 0.0)
	process.scale_min = 0.7
	process.scale_max = 1.3
	process.scale_curve = _grow_curve(-0.6)
	var ramp: Gradient = Gradient.new()
	ramp.set_color(0, Color(FIRE_CORE, 0.0))
	ramp.set_color(1, Color(EMBER, 0.0))
	ramp.add_point(0.12, Color(FIRE_CORE, 1.0))
	ramp.add_point(0.55, Color(Color("ffb35c"), 0.85))
	var ramp_texture: GradientTexture1D = GradientTexture1D.new()
	ramp_texture.gradient = ramp
	process.color_ramp = ramp_texture
	process.anim_speed_min = 1.0
	process.anim_speed_max = 1.4
	particles.process_material = process
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(size, size * 1.4)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.particles_anim_h_frames = 4
	material.particles_anim_v_frames = 4
	material.particles_anim_loop = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = load(FX + "flame_sheet.png")
	material.albedo_color = Color(2.2, 1.6, 1.0)
	quad.material = material
	particles.draw_pass_1 = quad
	return particles


## Steady snowfall in a box of the given width around the node, drifting with the wind.
static func _snowfall(count: int, width: float) -> GPUParticles3D:
	var particles: GPUParticles3D = GPUParticles3D.new()
	particles.amount = count
	particles.lifetime = 9.0
	particles.preprocess = 9.0
	particles.local_coords = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(
		Vector3(-width, -14.0, -width), Vector3(width, 18.0, width) * 2.0
	)
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(width * 0.5, 0.5, width * 0.5)
	process.direction = Vector3(0.3, -1.0, 0.1)
	process.spread = 12.0
	process.initial_velocity_min = 0.7
	process.initial_velocity_max = 1.3
	process.gravity = Vector3(0.25, -0.35, 0.05)
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.6
	process.turbulence_noise_scale = 4.0
	process.turbulence_influence_min = 0.05
	process.turbulence_influence_max = 0.15
	process.scale_min = 0.5
	process.scale_max = 1.0
	process.color = Color(SNOW, 0.85)
	particles.process_material = process
	particles.draw_pass_1 = _quad(0.035, "soft_dot.png", false)
	return particles


static func _quad(size: float, texture: String, glow: bool) -> QuadMesh:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(size, size)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = load(FX + texture)
	if glow:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(3.0, 2.0, 1.2)
	else:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	quad.material = material
	return quad


static func _fade_ramp(color: Color) -> GradientTexture1D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, color)
	gradient.set_color(1, Color(color, 0.0))
	gradient.add_point(0.6, Color(color, color.a * 0.8))
	var texture: GradientTexture1D = GradientTexture1D.new()
	texture.gradient = gradient
	return texture


static func _grow_curve(growth: float) -> CurveTexture:
	var curve: Curve = Curve.new()
	curve.max_value = 2.0
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, clampf(1.0 + growth, 0.0, 2.0)))
	var texture: CurveTexture = CurveTexture.new()
	texture.curve = curve
	return texture
