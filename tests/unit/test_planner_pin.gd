extends TestCase
## Pins PlannerAI.plan() decisions on hand-built mid-rally states, so speed-ups to the
## planner keep its choices. If a change is meant to alter decisions, re-pin by running
## `dump()` (prints the table below) and re-check `just duel`.

const DT := 1.0 / 60.0
const PROFILES: Array[String] = ["easy", "normal", "hard"]
## [profile][scenario] → target chosen by plan() before the 2026-12-12 optimisation.
const EXPECTED := {
	"easy": [Vector2(-2.2, -2.0), Vector2(-2.5, -6.825), Vector2(-2.5, -1.5)],
	"normal": [Vector2(-2.2, -2.0), Vector2(-3.75, -6.825), Vector2(-2.5, -1.5)],
	"hard": [Vector2(-2.2, -2.0), Vector2(-2.5, -8.6), Vector2(-2.5, -3.275)],
}


## Mid-rally state: both holes have moved for 3 s (history filled), the comet is free.
static func scenario(index: int) -> GravitySim:
	var cfg := SimConfig.new()
	cfg.rng_seed = 99
	var sim := GravitySim.new(cfg, DT)
	var comet_pos: Array[Vector2] = [Vector2(-1.5, -2.0), Vector2(2.5, 1.0), Vector2(0.3, -4.5)]
	var comet_vel: Array[Vector2] = [Vector2(1.2, -3.0), Vector2(-2.0, -1.5), Vector2(0.5, 2.5)]
	var ticks := 180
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


static func plan_for(profile_name: String, index: int) -> Vector2:
	var profile := load("res://config/ai/%s.tres" % profile_name) as AIProfile
	var ai := PlannerAI.new(profile, GravitySim.OPPONENT, 1)
	return ai.plan(scenario(index))


## Prints the EXPECTED table for the current planner.
static func dump() -> void:
	for profile_name in PROFILES:
		var row: Array[String] = []
		for i in 3:
			var p := plan_for(profile_name, i)
			row.append("Vector2(%.6f, %.6f)" % [p.x, p.y])
		print('\t"%s": [%s],' % [profile_name, ", ".join(row)])


func test_plan_targets_are_pinned() -> void:
	for profile_name in PROFILES:
		var expected: Array = EXPECTED[profile_name]
		for i in 3:
			var got := plan_for(profile_name, i)
			var want: Vector2 = expected[i]
			assert_true(
				got.distance_to(want) < 1e-4, "%s scenario %d: want %s, got %s" % [profile_name, i, want, got]
			)
