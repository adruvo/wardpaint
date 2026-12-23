class_name CreatureBursts
extends RefCounted
## The particle kits of the mora and the vodník (ParticleKit hands their kinds here): the
## mora's pale hair, cut loose by a hit and her whole body coming apart into strands at
## death; the vodník's water, splashing from hits and thrown jets, his body bursting into
## water at death, his soul pots' shards and the souls let out as cold lights, and the
## drops his coat sheds all the time.

## Pale hair as it reads at night (tinted particles ignore the moonlight).
const HAIR: Color = Color("aaa79f")
const WATER: Color = Color(0.62, 0.74, 0.8, 0.8)
const SHARD: Color = Color("7a5a44")
const SOUL: Color = Color(0.6, 0.9, 1.0)


static func make(kind: ParticleKit.Kind) -> GPUParticles3D:
	match kind:
		ParticleKit.Kind.HAIR_BURST:
			return ParticleKit.spray(
				12, 0.9, "hair_strand.png", HAIR, 0.35, 2.5, 1.5, 0.0, ParticleKit.Look.TINT
			)
		ParticleKit.Kind.HAIR_DEATH:
			# Long strands from all over her low body, drifting down slowly like cut hair.
			var hair: GPUParticles3D = ParticleKit.spray(
				90, 2.2, "hair_strand.png", HAIR, 0.6, 1.8, 0.6, 0.2, ParticleKit.Look.TINT
			)
			var strands: ParticleProcessMaterial = hair.process_material
			strands.spread = 80.0
			strands.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			strands.emission_box_extents = Vector3(0.5, 0.25, 0.7)
			strands.angular_velocity_min = -60.0
			strands.angular_velocity_max = 60.0
			return hair
		ParticleKit.Kind.WATER_SPLASH:
			return _water(26, 0.7, 0.07, 4.5, 30.0)
		ParticleKit.Kind.WATER_DEATH:
			var water: GPUParticles3D = _water(160, 1.3, 0.11, 6.5, 75.0)
			var body: ParticleProcessMaterial = water.process_material
			body.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			body.emission_box_extents = Vector3(0.45, 1.0, 0.45)
			return water
		ParticleKit.Kind.POT_SHARDS:
			var shards: GPUParticles3D = ParticleKit.spray(
				12, 0.8, "splinter.png", SHARD, 0.09, 4.0, 12.0, 0.0
			)
			var pieces: ParticleProcessMaterial = shards.process_material
			pieces.spread = 60.0
			return shards
		ParticleKit.Kind.SOUL_MOTES:
			var souls: GPUParticles3D = ParticleKit.spray(
				14, 1.8, "soft_dot.png", Color.WHITE, 0.09, 1.6, -1.8, -0.4, ParticleKit.Look.GLOW
			)
			var quad: QuadMesh = souls.draw_pass_1
			var glow: StandardMaterial3D = quad.material
			glow.albedo_color = Color(SOUL.r * 3.0, SOUL.g * 3.0, SOUL.b * 3.0)
			return souls
	return ParticleKit.spray(1, 0.1, "soft_dot.png", Color.WHITE, 0.1, 0.0, 0.0, 0.0)


## The steady drip from the vodník's coat hem: a ring of drops falling straight down.
static func drips(radius: float) -> GPUParticles3D:
	var particles: GPUParticles3D = ParticleKit.spray(
		24, 0.6, "droplet.png", WATER, 0.05, 0.3, 9.0, 0.0
	)
	particles.one_shot = false
	particles.explosiveness = 0.0
	particles.local_coords = false
	var process: ParticleProcessMaterial = particles.process_material
	process.direction = Vector3.DOWN
	process.spread = 5.0
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = radius
	process.emission_ring_inner_radius = radius * 0.8
	process.emission_ring_height = 0.0
	process.angular_velocity_min = 0.0
	process.angular_velocity_max = 0.0
	process.angle_min = 0.0
	process.angle_max = 0.0
	return particles


## Drops thrown along the burst's normal, falling hard, lit by the scene.
static func _water(
	count: int, lifetime: float, size: float, speed: float, spread: float
) -> GPUParticles3D:
	var particles: GPUParticles3D = ParticleKit.spray(
		count, lifetime, "droplet.png", WATER, size, speed, 11.0, -0.3
	)
	var process: ParticleProcessMaterial = particles.process_material
	process.spread = spread
	process.angular_velocity_min = 0.0
	process.angular_velocity_max = 0.0
	process.angle_min = 0.0
	process.angle_max = 0.0
	return particles
