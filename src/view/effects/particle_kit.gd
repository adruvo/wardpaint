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
	STRAW_SMOKE,
	SALT_BURST,
	SALT_CLOUD,
	BIND_WISPS,
	STAR_PUSH,
	MOTE_BURST,
	MOTE_DEATH,
	SPARK_BURST,
	ASH_BURST,
	ASH_DEATH,
	CLOTH_SCRAPS,
	CURSE_BURST,
	BREATH,
}

## How a burst is shaded: lit by the scene, tinted (unshaded, so backlit straw stays
## straw-gold instead of turning into black shapes against the sky) or glowing (additive).
enum Look { LIT, TINT, GLOW }

## The kinds ImpactEffects keeps pools of: one-shot bursts (fire and snowfall are steady).
const BURSTS: Array[Kind] = [
	Kind.SNOW_PUFF,
	Kind.SPLINTERS,
	Kind.STRAW_BURST,
	Kind.FUR_TUFT,
	Kind.EMBERS,
	Kind.STRAW_DEATH,
	Kind.FUR_DEATH,
	Kind.MUZZLE_SMOKE,
	Kind.STRAW_SMOKE,
	Kind.SALT_BURST,
	Kind.SALT_CLOUD,
	Kind.BIND_WISPS,
	Kind.STAR_PUSH,
	Kind.MOTE_BURST,
	Kind.MOTE_DEATH,
	Kind.SPARK_BURST,
	Kind.ASH_BURST,
	Kind.ASH_DEATH,
	Kind.CLOTH_SCRAPS,
	Kind.CURSE_BURST,
]

const FX: String = "res://assets/textures/fx/"
const SNOW: Color = Color("dce6f2")
## Straw as it reads at night: the gold of the art bible's straw, a little darker, because
## tinted particles ignore the moonlight that darkens everything else.
const STRAW_SHADE: Color = Color("9a7434")
const STRAW_SMOKE_COLOR: Color = Color(0.42, 0.38, 0.33, 0.5)
const FUR: Color = Color("6e6258")
const FROST: Color = Color("cfe2ff")
const WOOD: Color = Color("6b4a32")
const SMOKE: Color = Color(0.32, 0.33, 0.38, 0.55)
const FIRE_CORE: Color = Color("ffe08a")
const EMBER: Color = Color("e2582c")
const SALT: Color = Color("eeece6")
## The striga's ash and the violet of her curse (art bible palette, "Striga curse").
const ASH: Color = Color(0.3, 0.29, 0.3, 0.8)
const CLOTH: Color = Color("2a3050")
const CURSE: Color = Color("9d7bd8")
## Ward glows (content/wards): the knot's cold blue, the star's white.
const KNOT_GLOW: Color = Color(0.56, 0.78, 1.0)
const STAR_GLOW: Color = Color(1.0, 0.95, 0.84)


static func make(kind: Kind) -> GPUParticles3D:
	match kind:
		Kind.SNOW_PUFF:
			return _burst(10, 0.55, "snow_puff.png", SNOW, 0.28, 2.6, 3.0, 0.5)
		Kind.SPLINTERS:
			return _burst(9, 0.6, "splinter.png", WOOD, 0.12, 5.5, 14.0, 0.0)
		Kind.STRAW_BURST:
			return _burst(14, 0.55, "straw_strand.png", STRAW_SHADE, 0.1, 3.5, 9.0, -0.3, Look.TINT)
		Kind.FUR_TUFT:
			return _burst(12, 0.7, "fur.png", FUR.lerp(FROST, 0.3), 0.18, 3.5, 6.0, 0.0)
		Kind.EMBERS:
			return _burst(14, 0.9, "soft_dot.png", EMBER, 0.05, 3.0, -1.5, 0.0, Look.GLOW)
		Kind.STRAW_DEATH:
			# The whole body comes apart: strands start all over its silhouette (a box as tall
			# as the bubák round its core), so the burst covers what the eye was looking at.
			var straw: GPUParticles3D = _burst(
				90, 0.9, "straw_strand.png", STRAW_SHADE, 0.12, 2.4, 6.0, -0.6, Look.TINT
			)
			var process: ParticleProcessMaterial = straw.process_material
			process.spread = 65.0
			process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			process.emission_box_extents = Vector3(0.32, 0.75, 0.32)
			process.scale_max = 1.8
			process.color_ramp = _burn_ramp()
			return straw
		Kind.STRAW_SMOKE:
			return _burst(8, 1.0, "smoke.png", STRAW_SMOKE_COLOR, 0.55, 0.7, -0.5, 0.8)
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
		Kind.SALT_BURST:
			# Coarse salt and pot shards thrown wide; the pot bursts, it does not explode.
			var salt: GPUParticles3D = _burst(70, 0.8, "soft_dot.png", SALT, 0.05, 7.5, 9.0, 0.0)
			var grains: ParticleProcessMaterial = salt.process_material
			grains.spread = 95.0
			grains.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			grains.emission_sphere_radius = 0.15
			return salt
		Kind.SALT_CLOUD:
			return _burst(10, 1.5, "smoke.png", Color(0.86, 0.87, 0.9, 0.45), 1.2, 2.2, -0.2, 1.3)
		Kind.BIND_WISPS:
			return _glow_burst(16, 1.1, KNOT_GLOW, 0.06, 1.4, -1.2, 0.0)
		Kind.STAR_PUSH:
			var ring: GPUParticles3D = _glow_burst(36, 0.45, STAR_GLOW, 0.07, 0.0, 0.0, 0.0)
			var push: ParticleProcessMaterial = ring.process_material
			push.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			push.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
			push.emission_ring_radius = 0.25
			push.emission_ring_inner_radius = 0.2
			push.emission_ring_height = 0.0
			push.radial_velocity_min = 5.0
			push.radial_velocity_max = 6.5
			return ring
		Kind.MOTE_BURST:
			return _glow_burst(14, 0.5, Palette.wisp(), 0.05, 3.0, -0.6, -0.5)
		Kind.MOTE_DEATH:
			# The light shatters: motes fly from the whole ball and drift up as they fade.
			var motes: GPUParticles3D = _glow_burst(70, 1.3, Palette.wisp(), 0.06, 3.2, -1.0, -0.7)
			var scatter: ParticleProcessMaterial = motes.process_material
			scatter.spread = 180.0
			scatter.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			scatter.emission_sphere_radius = 0.15
			return motes
		Kind.SPARK_BURST:
			return _glow_burst(18, 0.4, Palette.wisp(), 0.04, 4.0, 2.0, -0.6)
		Kind.ASH_BURST:
			return _burst(14, 0.9, "smoke.png", ASH, 0.18, 1.6, -0.4, 0.8)
		Kind.ASH_DEATH:
			# She collapses into ash: a grey column that sinks and spreads.
			var ash: GPUParticles3D = _burst(36, 1.8, "smoke.png", ASH, 0.7, 1.2, 0.3, 1.0)
			var column: ParticleProcessMaterial = ash.process_material
			column.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			column.emission_box_extents = Vector3(0.3, 0.9, 0.3)
			return ash
		Kind.CLOTH_SCRAPS:
			var cloth: GPUParticles3D = _burst(22, 1.6, "splinter.png", CLOTH, 0.16, 2.2, 3.0, 0.2)
			var fall: ParticleProcessMaterial = cloth.process_material
			fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			fall.emission_box_extents = Vector3(0.3, 0.8, 0.3)
			fall.damping_min = 3.0
			fall.damping_max = 5.0
			return cloth
		Kind.CURSE_BURST:
			return _glow_burst(26, 1.0, CURSE, 0.08, 1.6, -1.4, 0.4)
		Kind.BREATH:
			var breath: GPUParticles3D = _burst(
				6, 1.4, "smoke.png", Color(0.8, 0.86, 0.95, 0.3), 0.2, 0.7, -0.15, 1.6
			)
			breath.one_shot = false
			breath.explosiveness = 0.85
			breath.emitting = true
			return breath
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
	look: Look = Look.LIT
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
	particles.draw_pass_1 = _quad(size, texture, look)
	return particles


## A glowing burst in a colour of its own (the ward effects), not the warm default.
static func _glow_burst(
	count: int,
	lifetime: float,
	color: Color,
	size: float,
	speed: float,
	gravity: float,
	growth: float
) -> GPUParticles3D:
	var particles: GPUParticles3D = _burst(
		count, lifetime, "soft_dot.png", Color.WHITE, size, speed, gravity, growth, Look.GLOW
	)
	var quad: QuadMesh = particles.draw_pass_1
	var material: StandardMaterial3D = quad.material
	material.albedo_color = Color(color.r * 3.0, color.g * 3.0, color.b * 3.0)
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
	particles.draw_pass_1 = _quad(0.035, "soft_dot.png", Look.LIT)
	return particles


static func _quad(size: float, texture: String, look: Look) -> QuadMesh:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(size, size)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = load(FX + texture)
	match look:
		Look.GLOW:
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.albedo_color = Color(3.0, 2.0, 1.2)
		Look.TINT:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		Look.LIT:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	quad.material = material
	return quad


## Straw that catches: gold, then glowing ember orange, then gone.
static func _burn_ramp() -> GradientTexture1D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, STRAW_SHADE)
	gradient.set_color(1, Color(EMBER, 0.0))
	gradient.add_point(0.35, Color("8a6228"))
	gradient.add_point(0.7, Color(EMBER, 0.9))
	var texture: GradientTexture1D = GradientTexture1D.new()
	texture.gradient = gradient
	return texture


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
