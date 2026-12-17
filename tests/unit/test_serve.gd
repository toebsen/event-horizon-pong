extends TestCase
## Serving: the first serve waits `first_serve_delay`, and with `auto_serve` off the comet
## waits for a controller's `request_serve`.

const DT := 1.0 / 60.0


func _sim(auto_serve: bool = true, delay: float = 0.5) -> GravitySim:
	var cfg := make_config()
	cfg.auto_serve = auto_serve
	cfg.first_serve_delay = delay
	return GravitySim.new(cfg, DT)


func _run(sim: GravitySim, seconds: float) -> void:
	for _i in int(seconds / DT):
		sim.step(DT)


func test_first_serve_comes_after_the_configured_delay() -> void:
	var sim := _sim(true, 0.5)
	_run(sim, 0.4)
	assert_eq(sim.comet.state, Comet.State.RESPAWNING, "still waiting before the delay")
	_run(sim, 0.2)
	assert_eq(sim.comet.state, Comet.State.FREE, "served after it")


func test_without_auto_serve_the_comet_waits_for_a_request() -> void:
	var sim := _sim(false)
	_run(sim, 5.0)
	assert_eq(sim.comet.state, Comet.State.RESPAWNING, "nothing serves it by itself")
	assert_true(sim.request_serve(GravitySim.PLAYER))
	assert_eq(sim.comet.state, Comet.State.FREE)


func test_a_request_can_name_the_lane_the_comet_flies_down() -> void:
	var sim := _sim(false)
	_run(sim, 1.0)
	sim.request_serve(GravitySim.PLAYER, 2.0)
	assert_eq(sim.comet.position.x, 2.0)
	assert_eq(sim.comet.velocity, Vector2(0.0, sim.cfg.serve_speed), "straight toward the player")


func test_a_request_serves_toward_the_asked_hole() -> void:
	var toward_player := _sim(false)
	_run(toward_player, 1.0)
	toward_player.request_serve(GravitySim.PLAYER)
	assert_gt(toward_player.comet.velocity.y, 0.0, "toward +z, the player's side")
	var toward_opponent := _sim(false)
	_run(toward_opponent, 1.0)
	toward_opponent.request_serve(GravitySim.OPPONENT)
	assert_lt(toward_opponent.comet.velocity.y, 0.0, "toward -z, the opponent's side")


func test_a_request_is_refused_while_the_comet_is_in_play_or_held() -> void:
	var sim := _sim(false)
	assert_false(sim.request_serve(GravitySim.PLAYER), "still inside the serve delay")
	_run(sim, 1.0)
	sim.request_serve(GravitySim.PLAYER)
	var velocity := sim.comet.velocity
	assert_false(sim.request_serve(GravitySim.OPPONENT), "comet already flying")
	assert_eq(sim.comet.velocity, velocity, "a refused request changes nothing")
	sim.comet.state = Comet.State.HELD
	assert_false(sim.request_serve(GravitySim.PLAYER), "a held comet can't be served")


func test_after_a_goal_a_waiting_comet_is_served_on_request() -> void:
	var sim := _sim(false)
	_run(sim, 1.0)
	sim.request_serve(GravitySim.PLAYER)
	sim.comet.position = Vector2(0.0, sim.cfg.goal_z - 0.01)
	sim.comet.velocity = Vector2(0.0, 12.0)
	sim.step(DT)
	assert_eq(sim.comet.state, Comet.State.RESPAWNING, "goal: comet waits")
	_run(sim, sim.cfg.respawn_delay + 1.0)
	assert_eq(sim.comet.state, Comet.State.RESPAWNING, "no auto serve")
	assert_true(sim.request_serve(GravitySim.PLAYER))
