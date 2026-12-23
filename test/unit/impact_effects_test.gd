extends GdUnitTestSuite


func test_death_bursts_spray_towards_the_eye_and_up() -> void:
	var spray: Vector3 = ImpactEffects.toward_eye(Vector3(0.0, 1.2, 0.0), Vector3(0.0, 1.6, 3.0))
	assert_float(spray.length()).is_equal_approx(1.0, 0.001)
	assert_float(spray.z).is_greater(0.7)
	assert_float(spray.y).is_greater(0.3)
	assert_float(absf(spray.x)).is_less(0.001)


func test_death_bursts_spray_up_when_the_eye_is_straight_above() -> void:
	var spray: Vector3 = ImpactEffects.toward_eye(Vector3(2.0, 0.6, 2.0), Vector3(2.0, 3.0, 2.0))
	assert_vector(spray).is_equal(Vector3.UP)


func test_straw_death_starts_all_over_the_body() -> void:
	var straw: GPUParticles3D = auto_free(ParticleKit.make(ParticleKit.Kind.STRAW_DEATH))
	var process: ParticleProcessMaterial = straw.process_material
	assert_int(process.emission_shape).is_equal(ParticleProcessMaterial.EMISSION_SHAPE_BOX)
	assert_float(process.emission_box_extents.y * 2.0).is_greater(1.2)
	assert_float(straw.lifetime).is_less_equal(1.0)


func test_creatures_come_apart_as_what_they_are_made_of() -> void:
	var hair: Array[ParticleKit.Kind] = ImpactEffects.death_kinds(Matter.Kind.HAIR)
	assert_array(hair).contains([ParticleKit.Kind.HAIR_DEATH])
	var water: Array[ParticleKit.Kind] = ImpactEffects.death_kinds(Matter.Kind.WATER)
	assert_array(water).contains([ParticleKit.Kind.WATER_DEATH])
	var straw: Array[ParticleKit.Kind] = ImpactEffects.death_kinds(Matter.Kind.STRAW)
	assert_array(straw).contains([ParticleKit.Kind.STRAW_DEATH, ParticleKit.Kind.EMBERS])
	var fur: Array[ParticleKit.Kind] = ImpactEffects.death_kinds(Matter.Kind.FUR)
	assert_array(fur).contains([ParticleKit.Kind.FUR_DEATH])
	assert_int(ImpactEffects.kind_for(Matter.Kind.HAIR)).is_equal(ParticleKit.Kind.HAIR_BURST)
	assert_int(ImpactEffects.kind_for(Matter.Kind.WATER)).is_equal(ParticleKit.Kind.WATER_SPLASH)


func test_every_creature_burst_has_a_pool_and_a_kit() -> void:
	for kind: ParticleKit.Kind in [
		ParticleKit.Kind.HAIR_BURST,
		ParticleKit.Kind.HAIR_DEATH,
		ParticleKit.Kind.WATER_SPLASH,
		ParticleKit.Kind.WATER_DEATH,
		ParticleKit.Kind.POT_SHARDS,
		ParticleKit.Kind.SOUL_MOTES,
	]:
		assert_bool(ParticleKit.BURSTS.has(kind)).is_true()
		var particles: GPUParticles3D = auto_free(ParticleKit.make(kind))
		assert_int(particles.amount).is_greater(1)
		assert_bool(particles.one_shot).is_true()
	var drips: GPUParticles3D = auto_free(CreatureBursts.drips(0.5))
	assert_bool(drips.one_shot).is_false()
	var hair: GPUParticles3D = auto_free(CreatureBursts.make(ParticleKit.Kind.HAIR_DEATH))
	assert_float(hair.lifetime).is_greater(1.5)


func test_the_mora_shows_in_light_and_not_beyond_its_reach() -> void:
	assert_float(MoraVeil.light_share(0.0, 7.0, 1.6)).is_equal(1.6)
	assert_float(MoraVeil.light_share(3.5, 7.0, 1.6)).is_equal_approx(0.4, 0.001)
	assert_float(MoraVeil.light_share(7.0, 7.0, 1.6)).is_equal(0.0)
	assert_float(MoraVeil.light_share(1.0, 0.0, 1.6)).is_equal(0.0)
