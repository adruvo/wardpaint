class_name SpiritBursts
extends RefCounted
## The particle kits of the bludička and the striga (ParticleKit hands their kinds here):
## the wisp's cold motes, scattered by a hit and flying from the whole ball at death, and its
## sparks bursting; the striga's ash, her whole body sinking into an ash column at death with
## scraps of her dark cloth, the violet burst of her curse bolt, and a wolf's breath in the cold.

## The striga's ash and the violet of her curse (art bible palette, "Striga curse").
const ASH: Color = Color(0.3, 0.29, 0.3, 0.8)
const CLOTH: Color = Color("2a3050")
const CURSE: Color = Color("9d7bd8")


static func make(kind: ParticleKit.Kind) -> GPUParticles3D:
	var wisp: Color = Palette.role(Palette.Role.WISP)
	match kind:
		ParticleKit.Kind.MOTE_BURST:
			return ParticleKit.glow_burst(14, 0.5, wisp, 0.05, 3.0, -0.6, -0.5)
		ParticleKit.Kind.MOTE_DEATH:
			# The light shatters: motes fly from the whole ball and drift up as they fade.
			var motes: GPUParticles3D = ParticleKit.glow_burst(70, 1.3, wisp, 0.06, 3.2, -1.0, -0.7)
			var scatter: ParticleProcessMaterial = motes.process_material
			scatter.spread = 180.0
			scatter.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			scatter.emission_sphere_radius = 0.15
			return motes
		ParticleKit.Kind.SPARK_BURST:
			return ParticleKit.glow_burst(18, 0.4, wisp, 0.04, 4.0, 2.0, -0.6)
		ParticleKit.Kind.ASH_BURST:
			return ParticleKit.spray(14, 0.9, "smoke.png", ASH, 0.18, 1.6, -0.4, 0.8)
		ParticleKit.Kind.ASH_DEATH:
			# She collapses into ash: a grey column that sinks and spreads.
			var ash: GPUParticles3D = ParticleKit.spray(
				36, 1.8, "smoke.png", ASH, 0.7, 1.2, 0.3, 1.0
			)
			var column: ParticleProcessMaterial = ash.process_material
			column.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			column.emission_box_extents = Vector3(0.3, 0.9, 0.3)
			return ash
		ParticleKit.Kind.CLOTH_SCRAPS:
			var cloth: GPUParticles3D = ParticleKit.spray(
				22, 1.6, "splinter.png", CLOTH, 0.16, 2.2, 3.0, 0.2
			)
			var fall: ParticleProcessMaterial = cloth.process_material
			fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			fall.emission_box_extents = Vector3(0.3, 0.8, 0.3)
			fall.damping_min = 3.0
			fall.damping_max = 5.0
			return cloth
		ParticleKit.Kind.CURSE_BURST:
			return ParticleKit.glow_burst(26, 1.0, CURSE, 0.08, 1.6, -1.4, 0.4)
		ParticleKit.Kind.BREATH:
			var breath: GPUParticles3D = ParticleKit.spray(
				6, 1.4, "smoke.png", Color(0.8, 0.86, 0.95, 0.3), 0.2, 0.7, -0.15, 1.6
			)
			breath.one_shot = false
			breath.explosiveness = 0.85
			breath.emitting = true
			return breath
	return ParticleKit.spray(1, 0.1, "soft_dot.png", Color.WHITE, 0.1, 0.0, 0.0, 0.0)
