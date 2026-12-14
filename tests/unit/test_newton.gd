extends TestCase
## Newtonian levels: `instant_gravity` removes the delay and the waves, `horizons` off removes the
## capture. With both at their defaults nothing changes (the rest of the suite covers that).

const DT := 1.0 / 60.0


func _newton(instant: bool, horizons: bool) -> SimConfig:
	var cfg := make_config()
	cfg.instant_gravity = instant
	cfg.horizons = horizons
	return cfg


func _record_ticks(hole: BlackHole, ticks: int) -> void:
	for _i in ticks:
		hole.record()


## Drives a comet through a hole, then spits, scores and jerks a hole. Returns the sim and the
## number of `wave_emitted` signals.
func _eventful_match(cfg: SimConfig) -> Array:
	var sim := GravitySim.new(cfg, DT)
	var count: Array[int] = [0]
	sim.wave_emitted.connect(func(_p: Vector2, _a: float) -> void: count[0] += 1)
	sim.comet.state = Comet.State.FREE
	sim.comet.position = sim.holes[1].position + Vector2(0.0, 0.2)
	sim.comet.velocity = Vector2.ZERO
	sim.step(DT)
	sim.comet.hold_time = cfg.min_hold_time
	sim.comet.state = Comet.State.HELD
	sim.comet.held_by = 1
	sim.request_spit(1, 0.0)
	sim.comet.position = Vector2(0.0, cfg.goal_z - 0.01)
	sim.comet.velocity = Vector2(0.0, 5.0)
	sim.step(DT)
	for i in 30:
		sim.holes[0].target = Vector2(5.0 if i % 2 == 0 else -5.0, 4.0)
		sim.step(DT)
	return [sim, count[0]]


func test_instant_gravity_is_felt_at_once() -> void:
	var sim := GravitySim.new(_newton(true, true), DT)
	var hole: BlackHole = sim.holes[0]
	hole.position = Vector2(0.0, 6.0)
	_record_ticks(hole, 120)
	var probe := Vector2(0.0, -4.0)  # 10 units away: 1.0 s late at c = 10, not here
	hole.position = Vector2(3.0, 6.0)
	_record_ticks(hole, 1)
	assert_almost(sim.retarded_state(hole, probe).x, 3.0, 0.01, "the far probe feels the new position")


func test_instant_gravity_emits_no_waves() -> void:
	var result := _eventful_match(_newton(true, true))
	var sim: GravitySim = result[0]
	assert_eq(result[1], 0, "no wave_emitted signal")
	assert_true(sim.waves.is_empty(), "no stored waves")
	assert_eq(sim.score[GravitySim.OPPONENT] + sim.score[GravitySim.PLAYER], 1, "the goal still counts")


func test_delayed_gravity_still_emits_waves_in_the_same_match() -> void:
	var result := _eventful_match(_newton(false, true))
	assert_gt(float(result[1]), 2.0, "capture, spit and goal ripple")


func test_without_horizons_a_comet_flies_through_a_hole() -> void:
	var sim := GravitySim.new(_newton(false, false), DT)
	var swallowed := [0]
	sim.swallowed.connect(func(_h: int) -> void: swallowed[0] += 1)
	var hole: BlackHole = sim.holes[1]
	sim.comet.state = Comet.State.FREE
	sim.comet.position = hole.position + Vector2(0.0, 1.5)
	sim.comet.velocity = Vector2(0.0, -8.0)
	var closest := INF
	for _i in 60:
		sim.step(DT)
		closest = minf(closest, sim.comet.position.distance_to(hole.position))
		if not sim.comet.is_free():
			break
	assert_lt(closest, sim.cfg.horizon_radius(hole.mass), "the comet reached the hole's old horizon")
	assert_eq(swallowed[0], 0, "never swallowed")
	assert_true(sim.comet.is_free() or sim.comet.state == Comet.State.RESPAWNING, "never held")


func test_helpers_follow_the_flags() -> void:
	var cfg := make_config()
	assert_almost(cfg.inverse_c(), 1.0 / cfg.c_gravity, 0.0)
	assert_almost(cfg.capture_radius(40.0), cfg.horizon_radius(40.0) * cfg.capture_factor, 0.0)
	cfg.instant_gravity = true
	cfg.horizons = false
	assert_almost(cfg.inverse_c(), 0.0, 0.0)
	assert_almost(cfg.capture_radius(40.0), 0.0, 0.0)


func test_no_near_pass_without_horizons() -> void:
	var sim := GravitySim.new(_newton(false, false), DT)
	var detector := NearPassDetector.new(1, 3.0, 1.5)
	var hole: BlackHole = sim.holes[1]
	sim.comet.state = Comet.State.FREE
	sim.comet.position = hole.position + Vector2(0.1, 0.0)
	assert_false(detector.update(sim))
	sim.comet.position = hole.position + Vector2(5.0, 0.0)
	assert_false(detector.update(sim), "nothing to graze, so no tick on the way out")


func test_planner_plans_legally_in_a_newtonian_world() -> void:
	for flags: Array in [[true, true], [false, false], [true, false]]:
		var cfg := _newton(flags[0], flags[1])
		var sim := GravitySim.new(cfg, DT)
		var ai := PlannerAI.new(AIProfile.new(), GravitySim.OPPONENT, 99)
		ai.attach(sim)
		sim.comet.state = Comet.State.FREE
		sim.comet.position = Vector2(0.5, 0.0)
		sim.comet.velocity = Vector2(0.0, -cfg.serve_speed)
		var hole: BlackHole = sim.holes[GravitySim.OPPONENT]
		for _i in int(4.0 / DT):
			ai.update(sim)
			sim.step(DT)
			assert_true(is_finite(hole.position.x) and is_finite(hole.position.y), "finite position")
		var target: Vector2 = ai.plan(sim)
		assert_true(is_finite(target.x) and is_finite(target.y), "finite plan %s" % str(flags))
		assert_true(target.y >= cfg.ai_zone.x - 0.001 and target.y <= cfg.ai_zone.y + 0.001, "plan in zone")
		if not flags[1]:
			assert_true(sim.comet.state != Comet.State.HELD, "nothing to swallow without horizons")


## Without a horizon nothing captures the comet, so it must never stay stuck to a hole. A point
## mass would trap it: deep in the well the speed cap throws energy away on every pass.
func test_a_hole_without_a_horizon_does_not_hold_the_comet() -> void:
	for instant in [true, false]:
		for seed_value in [1, 2, 3, 4]:
			var cfg := _newton(instant, false)
			cfg.rng_seed = seed_value
			var sim := GravitySim.new(cfg, DT)
			var stuck := 0.0
			var longest := 0.0
			while sim.time < 40.0 and not sim.is_over:
				sim.step(DT)
				var near := false
				for hole in sim.holes:
					near = near or sim.comet.position.distance_to(hole.position) < 1.5
				stuck = stuck + DT if near and sim.comet.is_free() else 0.0
				longest = maxf(longest, stuck)
			assert_lt(longest, 3.0, "instant %s, seed %d: longest stay by a hole" % [instant, seed_value])


## The owner's playtest: in a Newton level the AI kept the comet bound to its hole. The AI may
## carry it a moment, but the match must move on.
func test_the_ai_does_not_keep_the_comet_in_a_newton_level() -> void:
	var cfg := _newton(true, false)
	cfg.rng_seed = 3
	var sim := GravitySim.new(cfg, DT)
	var ai := PlannerAI.new(load("res://config/ai/normal.tres") as AIProfile, GravitySim.OPPONENT, 3)
	ai.attach(sim)
	var stuck := 0.0
	var longest := 0.0
	while sim.time < 30.0 and not sim.is_over:
		ai.update(sim)
		sim.step(DT)
		var near := sim.comet.position.distance_to(sim.holes[GravitySim.OPPONENT].position) < 1.5
		stuck = stuck + DT if near and sim.comet.is_free() else 0.0
		longest = maxf(longest, stuck)
	assert_lt(longest, 5.0, "longest stay by the AI's hole")
	assert_gt(sim.score[0] + sim.score[1], 0, "somebody scored")


## Without a horizon the comet falls deep into a hole's well. Its energy is capped, so it speeds up on
## the way in and slows down on the way out, as energy conservation says, so it leaves a still
## hole as fast as it came. A plain speed cap would have thrown the extra energy away.
func test_with_the_energy_cap_a_comet_leaves_a_still_hole_as_fast_as_it_came() -> void:
	var cfg := _newton(true, false)
	var sim := GravitySim.new(cfg, DT)
	var hole: BlackHole = sim.holes[GravitySim.PLAYER]
	hole.target = hole.position
	sim.holes[GravitySim.OPPONENT].target = sim.holes[GravitySim.OPPONENT].position
	sim.comet.state = Comet.State.FREE
	# Across the field, so it reaches neither a goal line nor a wall.
	sim.comet.position = hole.position + Vector2(-4.0, 0.3)
	sim.comet.velocity = Vector2(cfg.max_speed, 0.0)
	var fastest := 0.0
	while sim.comet.position.distance_to(hole.position) < 4.5 and sim.time < 3.0:
		sim.step(DT)
		fastest = maxf(fastest, sim.comet.velocity.length())
	assert_gt(fastest, cfg.max_speed * 1.2, "faster than the cap deep in the well")
	assert_almost(
		sim.comet.velocity.length(), cfg.max_speed, cfg.max_speed * 0.05, "leaves as fast as it came"
	)


## Chapter 1's tuning must let a still hole send a full-speed comet back (turn it past 90°).
func test_a_newton_level_can_return_a_full_speed_comet() -> void:
	var campaign := load("res://config/campaign/campaign.tres") as CampaignDef
	var cfg := MatchSetup.campaign_level(campaign.levels()[0]).config
	var best := 0.0
	for i in 30:
		var sim := GravitySim.new(cfg, DT)
		var hole: BlackHole = sim.holes[GravitySim.PLAYER]
		hole.target = hole.position
		sim.holes[GravitySim.OPPONENT].target = sim.holes[GravitySim.OPPONENT].position
		sim.comet.state = Comet.State.FREE
		sim.comet.position = hole.position + Vector2(0.05 + 0.05 * i, -4.0)
		sim.comet.velocity = Vector2(0.0, cfg.max_speed)
		while sim.comet.is_free() and sim.comet.position.distance_to(hole.position) < 4.5 and sim.time < 3.0:
			sim.step(DT)
		# Only a comet that flew clear and heads back up the field counts as returned.
		var v := sim.comet.velocity
		if sim.comet.is_free() and sim.comet.position.distance_to(hole.position) >= 4.5 and v.y < 0.0:
			best = maxf(best, rad_to_deg(absf(Vector2(0.0, 1.0).angle_to(v))))
	assert_gt(best, 90.0, "sharpest turn of a full-speed comet that left a still hole (got %.0f°)" % best)
