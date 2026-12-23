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
