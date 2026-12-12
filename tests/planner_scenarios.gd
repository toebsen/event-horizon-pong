class_name PlannerScenarios
extends RefCounted
## Hand-built mid-rally states for planner tests (deterministic, no AI warm-up needed).

const DT := 1.0 / 60.0
const COUNT := 3


## Mid-rally state: both holes have moved for `ticks` physics steps (3 s by default, so the
## history is not yet full; pass more to make the ring buffer wrap), the comet is free.
static func build(index: int, ticks: int = 180) -> GravitySim:
	var cfg := SimConfig.new()
	cfg.rng_seed = 99
	var sim := GravitySim.new(cfg, DT)
	var comet_pos: Array[Vector2] = [Vector2(-1.5, -2.0), Vector2(2.5, 1.0), Vector2(0.3, -4.5)]
	var comet_vel: Array[Vector2] = [Vector2(1.2, -3.0), Vector2(-2.0, -1.5), Vector2(0.5, 2.5)]
	for t in ticks:
		var u := float(t) / float(ticks)
		var player: BlackHole = sim.holes[GravitySim.PLAYER]
		var ai: BlackHole = sim.holes[GravitySim.OPPONENT]
		player.position = Vector2(sin(u * 3.0 + index) * 2.5, cfg.player_start_z - u * 0.8)
		ai.position = Vector2(cos(u * 2.0 + index) * 2.0, cfg.ai_start_z + u * 0.6)
		ai.mass = cfg.base_mass + 8.0 * index
		player.record()
		ai.record()
	sim.time = ticks * DT
	sim.comet.state = Comet.State.FREE
	sim.comet.position = comet_pos[index]
	sim.comet.velocity = comet_vel[index]
	return sim
