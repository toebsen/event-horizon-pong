extends TestCase

const DT := 1.0 / 60.0


func _sim_with_comet_at(pos: Vector2, vel: Vector2) -> GravitySim:
	var sim := GravitySim.new(make_config(), DT)
	sim.comet.state = Comet.State.FREE
	sim.comet.position = pos
	sim.comet.velocity = vel
	return sim


func test_crossing_bottom_line_scores_for_opponent() -> void:
	var sim := _sim_with_comet_at(Vector2(-5.0, 9.55), Vector2(0.0, 12.0))
	var scorers: Array[int] = []
	sim.goal_scored.connect(func(i: int) -> void: scorers.append(i))
	sim.step(DT)
	assert_eq(sim.score[GravitySim.OPPONENT], 1)
	assert_eq(scorers, [GravitySim.OPPONENT] as Array[int])
	assert_eq(sim.comet.state, Comet.State.RESPAWNING)
	assert_eq(sim.comet.serve_dir, 1, "serve goes to the player who conceded")


func test_crossing_top_line_scores_for_player() -> void:
	var sim := _sim_with_comet_at(Vector2(5.0, -9.55), Vector2(0.0, -12.0))
	sim.step(DT)
	assert_eq(sim.score[GravitySim.PLAYER], 1)


func test_serve_happens_after_delay() -> void:
	var sim := _sim_with_comet_at(Vector2(-5.0, 9.55), Vector2(0.0, 12.0))
	sim.step(DT)
	for _i in int(sim.cfg.respawn_delay / DT) + 2:
		sim.step(DT)
	assert_eq(sim.comet.state, Comet.State.FREE)
	assert_gt(sim.comet.velocity.y, 0.0, "served toward the player")


func test_match_ends_at_points_to_win() -> void:
	var sim := _sim_with_comet_at(Vector2(5.0, -9.55), Vector2(0.0, -12.0))
	sim.score[GravitySim.PLAYER] = sim.cfg.points_to_win - 1
	var winners: Array[int] = []
	sim.match_over.connect(func(i: int) -> void: winners.append(i))
	sim.step(DT)
	assert_true(sim.is_over)
	assert_eq(winners, [GravitySim.PLAYER] as Array[int])
	var t := sim.time
	sim.step(DT)
	assert_almost(sim.time, t, 0.0, "no simulation after the match ended")


func test_walls_bounce() -> void:
	var sim := _sim_with_comet_at(Vector2(5.55, 0.0), Vector2(8.0, 0.0))
	sim.step(DT)
	assert_lt(sim.comet.velocity.x, 0.0)
	assert_true(absf(sim.comet.position.x) <= sim.cfg.half_width)
