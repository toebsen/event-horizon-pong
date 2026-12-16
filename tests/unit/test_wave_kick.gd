extends TestCase
## Strain kick: with `wave_kick` on, a passing ripple pushes the comet down its slope. At 0
## (the default) waves stay visual.

const DT := 1.0 / 60.0
const WAVE_ORIGIN := Vector2(0.0, 0.0)
## A point on the ripple's shell (r = c * age) at age 0.5 s, where the slope is clearly nonzero.
const PROBE := Vector2(4.9, 0.0)


func _sim(kick: float) -> GravitySim:
	var cfg := make_config()
	cfg.wave_kick = kick
	var sim := GravitySim.new(cfg, DT)
	for _i in 60:
		for hole in sim.holes:
			hole.record()
	return sim


func _wave(sim: GravitySim, amplitude: float = 1.0) -> void:
	sim.waves.append(Vector4(WAVE_ORIGIN.x, WAVE_ORIGIN.y, sim.time, amplitude))


func _place_comet(sim: GravitySim, at: Vector2) -> void:
	sim.comet.state = Comet.State.FREE
	sim.comet.position = at
	sim.comet.velocity = Vector2.ZERO


func test_with_the_kick_off_a_passing_wave_does_not_move_the_comet() -> void:
	var with_wave := _sim(0.0)
	var without := _sim(0.0)
	for sim in [with_wave, without]:
		_place_comet(sim, PROBE)
		sim.time += 0.5
	with_wave.waves.append(Vector4(0.0, 0.0, 0.0, 1.0))
	with_wave.step(DT)
	without.step(DT)
	assert_eq(with_wave.comet.velocity, without.comet.velocity)


func test_a_passing_wave_pushes_the_comet_down_the_ripple_slope() -> void:
	var kicked := _sim(5.0)
	var plain := _sim(0.0)
	for sim in [kicked, plain]:
		_place_comet(sim, PROBE)
		_wave(sim)
		sim.time += 0.5
	var slope := SheetMath.wave_slope(
		PROBE, kicked.waves, kicked.time, kicked.cfg.c_gravity, kicked.cfg.wave_lifetime
	)
	assert_gt(slope.length(), 0.01, "the probe sits on a sloped part of the ripple")
	kicked.step(DT)
	plain.step(DT)
	var push := kicked.comet.velocity - plain.comet.velocity
	assert_gt(push.length(), 0.001, "the wave changed the velocity")
	assert_lt(push.dot(slope), 0.0, "the push points down the slope")


func test_a_faded_wave_does_not_push() -> void:
	var kicked := _sim(5.0)
	var plain := _sim(0.0)
	for sim in [kicked, plain]:
		_place_comet(sim, PROBE)
		_wave(sim)
		sim.time += sim.cfg.wave_lifetime + 0.5
	kicked.step(DT)
	plain.step(DT)
	assert_eq(kicked.comet.velocity, plain.comet.velocity)


func test_instant_gravity_has_no_waves_and_so_no_kick() -> void:
	var cfg := make_config()
	cfg.instant_gravity = true
	cfg.wave_kick = 5.0
	var sim := GravitySim.new(cfg, DT)
	sim.spit(GravitySim.PLAYER, 0.0)
	assert_true(sim.waves.is_empty(), "instant gravity emits no waves")
	var reference_cfg := make_config()
	reference_cfg.instant_gravity = true
	var reference := GravitySim.new(reference_cfg, DT)
	reference.spit(GravitySim.PLAYER, 0.0)
	for _i in 30:
		sim.step(DT)
		reference.step(DT)
	assert_eq(sim.comet.velocity, reference.comet.velocity)


func test_wave_slope_matches_a_finite_difference_of_the_height() -> void:
	var waves: Array[Vector4] = [Vector4(0.0, 0.0, 0.0, 1.0), Vector4(2.0, -1.0, 0.2, 0.6)]
	var now := 0.5
	var p := Vector2(4.6, 0.7)
	var h := 0.001
	var total := func(q: Vector2) -> float:
		var y := 0.0
		for w in waves:
			y += SheetMath.wave_height(q, w, now, 10.0, 2.6)
		return y
	var slope := SheetMath.wave_slope(p, waves, now, 10.0, 2.6)
	var fd_x: float = (total.call(p + Vector2(h, 0.0)) - total.call(p - Vector2(h, 0.0))) / (2.0 * h)
	var fd_z: float = (total.call(p + Vector2(0.0, h)) - total.call(p - Vector2(0.0, h))) / (2.0 * h)
	assert_true(slope.length() > 0.05, "a sloped spot")
	assert_almost(slope.x, fd_x, 0.01)
	assert_almost(slope.y, fd_z, 0.01)


func test_wave_slope_is_zero_outside_the_shell() -> void:
	var waves: Array[Vector4] = [Vector4(0.0, 0.0, 0.0, 1.0)]
	assert_eq(SheetMath.wave_slope(Vector2(2.0, 0.0), waves, 1.0, 10.0, 2.6), Vector2.ZERO)
	assert_eq(SheetMath.wave_slope(Vector2(20.0, 0.0), waves, 1.0, 10.0, 2.6), Vector2.ZERO)
