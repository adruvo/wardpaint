extends GdUnitTestSuite


func _track() -> GhostTrack:
	var track: GhostTrack = GhostTrack.new()
	for tick: int in 600:
		var t: float = float(tick) / 60.0
		track.record(1.0 / 60.0, Vector3(t * 10.0, sin(t), -t * 3.0), t * 0.5, 3)
	return track


func test_ghost_keeps_twenty_poses_a_second() -> void:
	var track: GhostTrack = _track()
	assert_int(track.sample_count()).is_between(199, 201)
	assert_float(track.duration()).is_equal_approx(10.0, 0.06)


func test_ghost_interpolates() -> void:
	var track: GhostTrack = _track()
	assert_vector(track.position_at(5.0)).is_equal_approx(
		Vector3(50, sin(5.0), -15), Vector3(0.2, 0.2, 0.2)
	)
	assert_float(track.yaw_at(2.0)).is_equal_approx(1.0, 0.03)
	assert_int(track.slot_at(3.0)).is_equal(3)
	assert_vector(track.position_at(99.0)).is_equal(track.positions[track.positions.size() - 1])


func test_ghost_bytes_round_trip_small() -> void:
	var track: GhostTrack = _track()
	var bytes: PackedByteArray = track.to_bytes()
	assert_int(bytes.size()).is_less(4000)
	var loaded: GhostTrack = GhostTrack.from_bytes(bytes)
	assert_object(loaded).is_not_null()
	assert_int(loaded.sample_count()).is_equal(track.sample_count())
	for index: int in track.sample_count():
		assert_vector(loaded.positions[index]).is_equal_approx(
			track.positions[index], Vector3(0.002, 0.002, 0.002)
		)


func test_ghost_rejects_garbage() -> void:
	assert_object(GhostTrack.from_bytes(PackedByteArray([1, 2, 3]))).is_null()
	var bytes: PackedByteArray = _track().to_bytes()
	bytes[10] = bytes[10] ^ 0xff
	bytes[20] = bytes[20] ^ 0xff
	var broken: GhostTrack = GhostTrack.from_bytes(bytes)
	if broken != null:
		assert_int(broken.sample_count()).is_greater(0)


func test_friction_slows_near_a_creature_and_not_far() -> void:
	var eye: Vector3 = Vector3.ZERO
	var cores: PackedVector3Array = PackedVector3Array([Vector3(0, 0, -10)])
	var on: float = AimAssist.friction(eye, Vector3.FORWARD, cores, AimAssist.Strength.STANDARD)
	assert_float(on).is_equal_approx(0.5, 0.001)
	var aside: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(8.0))
	assert_float(AimAssist.friction(eye, aside, cores, AimAssist.Strength.STANDARD)).is_equal(1.0)
	var edge: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(4.25))
	var middle: float = AimAssist.friction(eye, edge, cores, AimAssist.Strength.STANDARD)
	assert_float(middle).is_between(0.6, 0.9)
	assert_float(AimAssist.friction(eye, Vector3.FORWARD, cores, AimAssist.Strength.OFF)).is_equal(
		1.0
	)


func test_magnetism_bends_only_inside_its_cone() -> void:
	var eye: Vector3 = Vector3.ZERO
	var cores: PackedVector3Array = PackedVector3Array([Vector3(0.2, 0, -10)])
	var bent: Vector3 = AimAssist.magnetised(
		eye, Vector3.FORWARD, cores, AimAssist.Strength.STANDARD
	)
	assert_vector(bent).is_equal_approx(
		Vector3(0.2, 0, -10).normalized(), Vector3(0.001, 0.001, 0.001)
	)
	var far: PackedVector3Array = PackedVector3Array([Vector3(1.0, 0, -10)])
	(
		assert_vector(AimAssist.magnetised(eye, Vector3.FORWARD, far, AimAssist.Strength.STANDARD))
		. is_equal(Vector3.FORWARD)
	)
	(
		assert_vector(AimAssist.magnetised(eye, Vector3.FORWARD, cores, AimAssist.Strength.OFF))
		. is_equal(Vector3.FORWARD)
	)
