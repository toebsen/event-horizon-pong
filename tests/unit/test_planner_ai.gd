extends TestCase
## Behavioural tests for the opponent. These are small simulations, so they
## take a few seconds — keep the counts low.

const DT := 1.0 / 60.0


func _make(profile: AIProfile) -> Array:
	var sim := GravitySim.new(make_config(), DT)
	var ai := PlannerAI.new(profile, GravitySim.OPPONENT, 99)
	ai.attach(sim)
	return [sim, ai]


func test_hard_ai_returns_most_comets() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var rallies := 6
	var returned := 0
	for _r in rallies:
		var pair := _make(AIProfile.new())  # defaults = hard
		var sim: GravitySim = pair[0]
		var ai: PlannerAI = pair[1]
		var ang := rng.randf_range(-0.45, 0.45)
		sim.comet.state = Comet.State.FREE
		sim.comet.position = Vector2(rng.randf_range(-1.0, 1.0), 0.0)
		sim.comet.velocity = Vector2(sin(ang), -cos(ang)) * sim.cfg.serve_speed
		for _i in int(5.0 / DT):
			ai.update(sim)
			sim.step(DT)
			if sim.score[GravitySim.PLAYER] > 0:
				break  # conceded
			if sim.comet.is_free() and sim.comet.position.y > 1.0 and sim.comet.velocity.y > 0.0:
				returned += 1
				break
	assert_true(returned >= rallies - 2, "returned %d of %d" % [returned, rallies])


func test_ai_spits_a_swallowed_comet_toward_player() -> void:
	var pair := _make(AIProfile.new())
	var sim: GravitySim = pair[0]
	var ai: PlannerAI = pair[1]
	sim.comet.state = Comet.State.FREE
	sim.comet.position = sim.holes[1].position
	sim.step(DT)
	assert_eq(sim.comet.state, Comet.State.HELD)
	for _i in int(2.0 / DT):
		ai.update(sim)
		sim.step(DT)
		if sim.comet.is_free():
			break
	assert_true(sim.comet.is_free(), "AI spat within 2 s")
	assert_gt(sim.comet.velocity.y, 0.0, "toward the player's goal")


func test_aim_avoids_the_opponent_side() -> void:
	var pair := _make(AIProfile.new())
	var sim: GravitySim = pair[0]
	var ai: PlannerAI = pair[1]
	sim.holes[0].position = Vector2(3.0, 6.5)
	assert_lt(ai.aim_angle(sim), 0.0, "player on the right → aim left")
	sim.holes[0].position = Vector2(-3.0, 6.5)
	assert_gt(ai.aim_angle(sim), 0.0)
