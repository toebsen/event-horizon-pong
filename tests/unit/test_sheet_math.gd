extends TestCase


func test_wave_is_zero_outside_its_shell() -> void:
	var w := Vector4(0.0, 0.0, 0.0, 1.0)
	# At t = 1 s and c = 10 the shell is at r ≈ 10.
	assert_almost(SheetMath.wave_height(Vector2(2.0, 0.0), w, 1.0, 10.0, 2.6), 0.0)
	assert_true(absf(SheetMath.wave_height(Vector2(9.8, 0.0), w, 1.0, 10.0, 2.6)) > 0.0)


func test_wave_fades_out() -> void:
	var w := Vector4(0.0, 0.0, 0.0, 1.0)
	assert_almost(SheetMath.wave_height(Vector2(26.0, 0.0), w, 2.6, 10.0, 2.6), 0.0)


func test_a_wave_arrives_once_when_its_front_passes() -> void:
	var waves: Array[Vector4] = [Vector4(0.0, 0.0, 0.0, 1.0)]
	var p := Vector2(5.0, 0.0)
	# c = 10: the front reaches r = 5 at t = 0.5 s.
	assert_almost(SheetMath.wave_arrivals(p, waves, 0.3, 0.45, 10.0), 0.0, 0.001, "not there yet")
	assert_almost(SheetMath.wave_arrivals(p, waves, 0.45, 0.55, 10.0), SheetMath.wave_falloff(5.0))
	assert_almost(SheetMath.wave_arrivals(p, waves, 0.55, 0.7, 10.0), 0.0, 0.001, "already passed")


func test_a_farther_detector_feels_a_weaker_wave() -> void:
	assert_lt(SheetMath.wave_falloff(8.0), SheetMath.wave_falloff(2.0))
	assert_almost(SheetMath.wave_falloff(0.0), 1.0)


func test_sheet_dips_under_holes_and_is_clamped() -> void:
	var sim := GravitySim.new(make_config(), 1.0 / 60.0)
	var under := sim.sheet_height(sim.holes[0].position)
	var between := sim.sheet_height(Vector2(5.0, 0.0))
	assert_lt(under, between, "deeper under the hole")
	assert_true(under >= -SheetMath.MAX_DEPTH - 0.0001)
