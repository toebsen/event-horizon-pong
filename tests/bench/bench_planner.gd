extends BenchCase
## PlannerAI.plan cost per difficulty profile on a frozen mid-field state.

var _sim: GravitySim


func before_all() -> void:
	_sim = SimFixture.build()


func bench_plan_easy(b: Bencher) -> void:
	_bench_plan(b, "easy")


func bench_plan_normal(b: Bencher) -> void:
	_bench_plan(b, "normal")


func bench_plan_hard(b: Bencher) -> void:
	_bench_plan(b, "hard")


func _bench_plan(b: Bencher, profile_name: String) -> void:
	var profile := SimFixture.load_profile(profile_name)
	var ai := PlannerAI.new(profile, GravitySim.PLAYER, 1)
	var count := ai._candidates(_sim.holes[GravitySim.PLAYER], _sim.comet).size()
	b.note = "candidates=%d horizon_steps=%d" % [count, profile.horizon_steps]
	b.iter(func() -> void: ai.plan(_sim))


func bench_tick_easy(b: Bencher) -> void:
	_bench_tick(b, "easy")


func bench_tick_normal(b: Bencher) -> void:
	_bench_tick(b, "normal")


func bench_tick_hard(b: Bencher) -> void:
	_bench_tick(b, "hard")


## Worst single `update()` tick while planning: the first slice (snapshot, candidates and
## one slice of evaluations), as the AI spreads a plan over its think interval.
func _bench_tick(b: Bencher, profile_name: String) -> void:
	var profile := SimFixture.load_profile(profile_name)
	var ai := PlannerAI.new(profile, GravitySim.PLAYER, 1)
	var ticks: int = maxi(1, floori(profile.think_interval / _sim.fixed_dt))
	var count := ai._candidates(_sim.holes[GravitySim.PLAYER], _sim.comet).size()
	var per_tick: int = ceili(float(count) / float(ticks))
	b.note = "candidates/tick=%d over %d ticks" % [per_tick, ticks]
	b.iter(
		func() -> void:
			ai._begin_plan(_sim)
			ai._evaluate_next(_sim, per_tick)
	)
