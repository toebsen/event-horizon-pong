class_name SimFixture
extends RefCounted
## Builds a realistic frozen game state for benches: two AIs have played past the history
## window, the comet is FREE and mid-field, and waves are active. Deterministic per seed.
## Benchmarks only read it, so repeated calls on the frozen state are valid.

const DT := 1.0 / 60.0
const MAX_SECONDS := 120.0


static func load_profile(profile_name: String) -> AIProfile:
	return load("res://config/ai/%s.tres" % profile_name) as AIProfile


static func make_config(seed_value: int) -> SimConfig:
	var cfg := (load("res://config/default_sim_config.tres") as SimConfig).duplicate() as SimConfig
	cfg.rng_seed = seed_value
	cfg.points_to_win = 1_000_000
	cfg.player_speed = cfg.ai_speed
	return cfg


## Plays hard (seat 0) vs normal (seat 1) until the state described above is reached.
static func build(seed_value: int = 7) -> GravitySim:
	var sim := GravitySim.new(make_config(seed_value), DT)
	var ais: Array[PlannerAI] = [
		PlannerAI.new(load_profile("hard"), GravitySim.PLAYER, seed_value * 2 + 1),
		PlannerAI.new(load_profile("normal"), GravitySim.OPPONENT, seed_value * 2 + 2),
	]
	for ai in ais:
		ai.attach(sim)
	var warm: float = sim.cfg.history_seconds + 1.0
	while sim.time < MAX_SECONDS:
		for ai in ais:
			ai.update(sim)
		sim.step(DT)
		if sim.time < warm or sim.comet.state != Comet.State.FREE:
			continue
		if absf(sim.comet.position.y) < 3.0 and not sim.waves.is_empty():
			return sim
	push_error("SimFixture: no mid-field FREE comet state reached for seed %d" % seed_value)
	return sim
