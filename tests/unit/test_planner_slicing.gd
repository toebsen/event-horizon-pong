extends TestCase
## Spread planning: no single tick scores the whole plan, and the target the AI lands on is the
## one planning in one go would have picked at the moment the plan started.


## One physics tick as the match runs it: AI first, then the sim records history and advances.
func _tick(sim: GravitySim, ai: PlannerAI) -> void:
	ai.update(sim)
	for hole in sim.holes:
		hole.record()
	sim.time += sim.fixed_dt


func _hard() -> AIProfile:
	return _profile("hard")


## A difficulty profile without aim noise, so the sliced and one-shot targets compare exactly.
func _profile(profile_name: String) -> AIProfile:
	var profile := (load("res://config/ai/%s.tres" % profile_name) as AIProfile).duplicate() as AIProfile
	profile.target_noise = 0.0
	return profile


func test_sliced_plan_lands_on_the_one_shot_choice_within_one_think_interval() -> void:
	# 180 history ticks leave the ring buffer part-empty; 400 make it wrap while the plan runs.
	for profile_name in ["easy", "normal", "hard"]:
		var profile := _profile(profile_name)
		var ticks_per_think: int = floori(profile.think_interval / PlannerScenarios.DT)
		for history in [180, 400]:
			for i in PlannerScenarios.COUNT:
				var tag := "%s, history %d, scenario %d" % [profile_name, history, i]
				var one_shot := PlannerAI.new(profile, GravitySim.OPPONENT, 1)
				var want := one_shot.plan(PlannerScenarios.build(i, history))
				var sim := PlannerScenarios.build(i, history)
				var ai := PlannerAI.new(profile, GravitySim.OPPONENT, 1)
				_tick(sim, ai)
				var ticks := 1
				while ai.is_planning() and ticks < 100:
					_tick(sim, ai)
					ticks += 1
				var got: Vector2 = sim.holes[GravitySim.OPPONENT].target
				assert_true(got.distance_to(want) < 1e-4, "%s: want %s, got %s" % [tag, want, got])
				assert_true(ticks >= 2, "%s: spread over several ticks (took %d)" % [tag, ticks])
				assert_true(ticks <= ticks_per_think, "%s: done within one think (took %d)" % [tag, ticks])


func test_plan_is_dropped_when_the_comet_is_swallowed_mid_plan() -> void:
	var sim := PlannerScenarios.build(0)
	var ai := PlannerAI.new(_hard(), GravitySim.OPPONENT, 1)
	var before: Vector2 = sim.holes[GravitySim.OPPONENT].target
	_tick(sim, ai)
	assert_true(ai.is_planning(), "plan started")
	sim.comet.state = Comet.State.HELD
	sim.comet.held_by = GravitySim.PLAYER
	_tick(sim, ai)
	assert_false(ai.is_planning(), "plan dropped")
	assert_eq(sim.holes[GravitySim.OPPONENT].target, before, "stale plan never applied")
