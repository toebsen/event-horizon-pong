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
