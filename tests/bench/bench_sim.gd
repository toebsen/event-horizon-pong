extends BenchCase
## Core GravitySim hot paths: tick, retarded lookup, spacetime sheet height.

var _sim: GravitySim


func before_all() -> void:
	_sim = SimFixture.build()


func bench_step(b: Bencher) -> void:
	# A private live sim (stepped for real, no controllers) so the shared fixture stays frozen.
	var sim := SimFixture.build()
	sim.cfg.points_to_win = 1_000_000
	b.note = "comet=%s" % ("FREE" if sim.comet.state == Comet.State.FREE else "other")
	b.iter(func() -> void: sim.step(SimFixture.DT))


func bench_retarded_state(b: Bencher) -> void:
	var hole := _sim.holes[GravitySim.OPPONENT]
	var p := _sim.comet.position
	b.note = "history_samples=%d" % hole.history.count
	b.iter(func() -> void: _sim.retarded_state(hole, p))


func bench_sheet_height(b: Bencher) -> void:
	var p := Vector2(1.5, 0.5)
	b.note = "waves=%d" % _sim.waves.size()
	b.iter(func() -> void: _sim.sheet_height(p))


func bench_step_wave_kick(b: Bencher) -> void:
	var sim := SimFixture.build()
	sim.cfg.points_to_win = 1_000_000
	sim.cfg.wave_kick = 1.0
	b.note = "waves=%d kick=on" % sim.waves.size()
	b.iter(func() -> void: sim.step(SimFixture.DT))
