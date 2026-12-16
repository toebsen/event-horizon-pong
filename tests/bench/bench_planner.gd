extends BenchCase
## PlannerAI.plan cost per difficulty profile on a frozen mid-field state.

var _sim: GravitySim
## The same frozen state with two wells in the field (campaign level 3.3).
var _sim_wells: GravitySim


func before_all() -> void:
	_sim = SimFixture.build()
	_sim_wells = SimFixture.build()
	var wells: Array[GravityWell] = []
	for x in [-3.0, 3.0]:
		var w := GravityWell.new()
		w.position = Vector2(x, 0.0)
		w.mass = 25.0
		wells.append(w)
	_sim_wells.cfg.wells = wells  # assign: `duplicate()` shares the base config's array


func bench_plan_easy(b: Bencher) -> void:
	_bench_plan(b, "easy")


func bench_plan_normal(b: Bencher) -> void:
	_bench_plan(b, "normal")


func bench_plan_hard(b: Bencher) -> void:
	_bench_plan(b, "hard")


func bench_plan_hard_wells(b: Bencher) -> void:
	_bench_plan(b, "hard", _sim_wells)


func _bench_plan(b: Bencher, profile_name: String, sim: GravitySim = _sim) -> void:
	var profile := SimFixture.load_profile(profile_name)
	var ai := PlannerAI.new(profile, GravitySim.PLAYER, 1)
	var count := ai._candidates(sim.holes[GravitySim.PLAYER], sim.comet).size()
	b.note = "candidates=%d horizon_steps=%d" % [count, profile.horizon_steps]
	b.iter(func() -> void: ai.plan(sim))


func bench_tick_easy(b: Bencher) -> void:
	_bench_tick(b, "easy")


func bench_tick_normal(b: Bencher) -> void:
	_bench_tick(b, "normal")


func bench_tick_hard(b: Bencher) -> void:
	_bench_tick(b, "hard")


func bench_tick_hard_wells(b: Bencher) -> void:
	_bench_tick(b, "hard", _sim_wells)


## Worst single `update()` tick while planning: the first slice (snapshot, candidates and
## one slice of evaluations), as the AI spreads a plan over its think interval.
func _bench_tick(b: Bencher, profile_name: String, sim: GravitySim = _sim) -> void:
	var profile := SimFixture.load_profile(profile_name)
	var ai := PlannerAI.new(profile, GravitySim.PLAYER, 1)
	var ticks: int = maxi(1, floori(profile.think_interval / sim.fixed_dt))
	var count := ai._candidates(sim.holes[GravitySim.PLAYER], sim.comet).size()
	var per_tick: int = ceili(float(count) / float(ticks))
	b.note = "candidates/tick=%d over %d ticks" % [per_tick, ticks]
	b.iter(
		func() -> void:
			ai._begin_plan(sim)
			ai._evaluate_next(sim, per_tick)
	)
