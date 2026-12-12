extends TestCase

const DT := 1.0 / 60.0


func _sim_with_free_comet() -> GravitySim:
	var sim := GravitySim.new(make_config(), DT)
	# Park the opponent in a corner so it doesn't interfere.
	var opp: BlackHole = sim.holes[1]
	opp.position = Vector2(5.0, -8.5)
	opp.target = opp.position
	for _i in 240:
		opp.record()
		sim.holes[0].record()
	sim.comet.state = Comet.State.FREE
	return sim


func _step(sim: GravitySim, seconds: float) -> void:
	for _i in int(round(seconds / DT)):
		sim.step(DT)


func test_crossing_the_horizon_swallows() -> void:
	var sim := _sim_with_free_comet()
	var hole: BlackHole = sim.holes[0]
	var events: Array[int] = []
	sim.swallowed.connect(func(i: int) -> void: events.append(i))
	sim.comet.position = hole.position + Vector2(0.0, -0.2)
	sim.comet.velocity = Vector2(0.0, 1.0)
	sim.step(DT)
	assert_eq(sim.comet.state, Comet.State.HELD)
	assert_eq(sim.comet.held_by, 0)
	assert_eq(events, [0] as Array[int])
	assert_almost(hole.mass, sim.cfg.base_mass + sim.cfg.swallow_mass_gain, 0.2)


func test_spit_needs_min_hold_time_then_fires_at_opponent() -> void:
	var sim := _sim_with_free_comet()
	var hole: BlackHole = sim.holes[0]
	sim.comet.position = hole.position
	sim.step(DT)
	assert_false(sim.request_spit(0, 0.0), "too early")
	_step(sim, 0.2)
	assert_true(sim.request_spit(0, 0.0))
	assert_eq(sim.comet.state, Comet.State.FREE)
	assert_lt(sim.comet.velocity.y, 0.0, "player attacks toward -z")
	assert_almost(sim.comet.velocity.length(), sim.cfg.spit_speed, 0.01)


func test_only_the_holder_can_spit() -> void:
	var sim := _sim_with_free_comet()
	sim.comet.position = sim.holes[0].position
	sim.step(DT)
	_step(sim, 0.3)
	assert_false(sim.request_spit(1, 0.0))


func test_spit_escapes_even_at_max_mass() -> void:
	for mass: float in [40.0, 75.0, 110.0]:
		var sim := _sim_with_free_comet()
		var hole: BlackHole = sim.holes[0]
		hole.mass = mass
		sim.comet.position = hole.position
		sim.step(DT)
		_step(sim, 0.2)
		sim.request_spit(0, 0.0)
		_step(sim, 0.8)
		assert_true(
			sim.comet.state != Comet.State.HELD or sim.comet.held_by != 0, "re-swallowed at mass %.0f" % mass
		)
		assert_gt(sim.comet.position.distance_to(hole.position), 3.0, "escaped at mass %.0f" % mass)


func test_auto_spit_after_max_hold_time() -> void:
	var sim := _sim_with_free_comet()
	sim.comet.position = sim.holes[0].position
	sim.step(DT)
	_step(sim, sim.cfg.max_hold_time + 0.1)
	assert_eq(sim.comet.state, Comet.State.FREE)


func test_aim_follows_sideways_velocity() -> void:
	var sim := _sim_with_free_comet()
	sim.holes[0].velocity = Vector2(4.0, 0.0)
	assert_almost(sim.velocity_aim(0), 0.4)
	sim.holes[0].velocity = Vector2(-100.0, 0.0)
	assert_almost(sim.velocity_aim(0), -sim.cfg.spit_max_angle)
