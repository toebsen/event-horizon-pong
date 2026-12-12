extends TestCase


func test_wave_is_zero_outside_its_shell() -> void:
	var w := Vector4(0.0, 0.0, 0.0, 1.0)
	# At t = 1 s and c = 10 the shell is at r ≈ 10.
	assert_almost(SheetMath.wave_height(Vector2(2.0, 0.0), w, 1.0, 10.0, 2.6), 0.0)
	assert_true(absf(SheetMath.wave_height(Vector2(9.8, 0.0), w, 1.0, 10.0, 2.6)) > 0.0)


func test_wave_fades_out() -> void:
	var w := Vector4(0.0, 0.0, 0.0, 1.0)
	assert_almost(SheetMath.wave_height(Vector2(26.0, 0.0), w, 2.6, 10.0, 2.6), 0.0)


func test_sheet_dips_under_holes_and_is_clamped() -> void:
	var sim := GravitySim.new(make_config(), 1.0 / 60.0)
	var under := sim.sheet_height(sim.holes[0].position)
	var between := sim.sheet_height(Vector2(5.0, 0.0))
	assert_lt(under, between, "deeper under the hole")
	assert_true(under >= -SheetMath.MAX_DEPTH - 0.0001)
