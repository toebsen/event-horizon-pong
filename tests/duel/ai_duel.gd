class_name AIDuel
extends RefCounted
## Plays headless AI-vs-AI matches for difficulty tuning. Deterministic for a given seed.
## Both seats use SimConfig.ai_speed so only the profiles differ; alternate seats to cancel
## any remaining field asymmetry.

const DT := 1.0 / 60.0


## Plays one match. `seat0` controls hole 0 (bottom), `seat1` hole 1 (top).
## Returns {winner: int (-1 = timed out), score: PackedInt32Array, seconds: float,
## max_tick_ms: float, mean_tick_ms: float} (tick = both AIs' update for one physics step).
static func play(
	seat0: AIProfile, seat1: AIProfile, seed_value: int, base: SimConfig, max_seconds: float = 900.0
) -> Dictionary:
	var cfg := base.duplicate() as SimConfig
	cfg.rng_seed = seed_value
	cfg.player_speed = cfg.ai_speed
	var sim := GravitySim.new(cfg, DT)
	var ais: Array[PlannerAI] = [
		PlannerAI.new(seat0, GravitySim.PLAYER, seed_value * 2 + 1),
		PlannerAI.new(seat1, GravitySim.OPPONENT, seed_value * 2 + 2),
	]
	for ai in ais:
		ai.attach(sim)

	var max_tick_us := 0
	var total_tick_us := 0
	var ticks := 0
	while not sim.is_over and sim.time < max_seconds:
		var t0 := Time.get_ticks_usec()
		for ai in ais:
			ai.update(sim)
		var tick_us := Time.get_ticks_usec() - t0
		max_tick_us = maxi(max_tick_us, tick_us)
		total_tick_us += tick_us
		ticks += 1
		sim.step(DT)
	return {
		"winner": _winner(sim),
		"score": sim.score,
		"seconds": sim.time,
		"max_tick_ms": max_tick_us / 1000.0,
		"mean_tick_ms": total_tick_us / 1000.0 / maxf(1.0, ticks),
	}


static func _winner(sim: GravitySim) -> int:
	if not sim.is_over:
		return -1
	return GravitySim.PLAYER if sim.score[0] > sim.score[1] else GravitySim.OPPONENT
