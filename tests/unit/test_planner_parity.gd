extends TestCase
## The planner inlines the sim's gravity (retarded solve, softening, wells) on locals for speed.
## This pins the copy to the original: at every point the planner's model visits, the
## acceleration it applied equals `GravitySim.acceleration_at`, and the speed cap it applied equals
## the sim's (`SimConfig.speed_cap` of `GravitySim.depth_at`, an energy cap without horizons).
##
## The planner's own hole is held still (speed 0), so its model and the sim agree on where it is.
## The other hole moved through the history, so a finite `c` makes its delayed position differ from
## its current one, and an error in the delay would show.

const DT := 1.0 / 60.0
const EPSILON := 1e-3
const HARD := preload("res://config/ai/hard.tres")


func _well(x: float, z: float, mass: float, radius: float) -> GravityWell:
	var w := GravityWell.new()
	w.position = Vector2(x, z)
	w.mass = mass
	w.radius = radius
	return w


func _sim(instant: bool, horizons: bool) -> GravitySim:
	var cfg := make_config()
	cfg.instant_gravity = instant
	cfg.horizons = horizons
	var wells: Array[GravityWell] = [_well(2.2, -0.5, 35.0, 0.4), _well(-2.4, 1.0, 20.0, 0.7)]
	cfg.wells = wells
	var sim := GravitySim.new(cfg, DT)
	var ticks: int = sim.holes[0].history.capacity
	var still: BlackHole = sim.holes[GravitySim.OPPONENT]
	still.max_speed = 0.0
	still.position = Vector2(1.0, -6.5)
	for t in ticks:
		var u := float(t) / float(ticks)
		sim.holes[GravitySim.PLAYER].position = Vector2(-3.0 + 5.0 * u, 7.5 - 2.0 * u)
		for hole in sim.holes:
			hole.record()
	sim.time = float(ticks) * DT
	sim.comet.state = Comet.State.FREE
	sim.comet.position = Vector2(-0.8, -1.5)
	sim.comet.velocity = Vector2(1.5, 3.0)
	return sim


## Largest difference between the planner's acceleration or speed cap and the sim's over the
## planned path.
func _worst_gap(sim: GravitySim) -> float:
	var ai := PlannerAI.new(HARD, GravitySim.OPPONENT, 1)
	ai.probe = true
	ai.plan(sim)
	assert_gt(ai.probe_positions.size(), 10.0, "the planned path has steps to compare")
	var worst := 0.0
	for i in ai.probe_positions.size():
		var p := ai.probe_positions[i]
		var gap := (ai.probe_accelerations[i] - sim.acceleration_at(p)).length()
		var cap_gap := absf(ai.probe_caps[i] - sim.cfg.speed_cap(sim.depth_at(p)))
		worst = maxf(worst, maxf(gap, cap_gap))
	return worst


func test_planner_gravity_matches_the_sim_with_default_flags() -> void:
	assert_lt(_worst_gap(_sim(false, true)), EPSILON, "finite c, horizons on")


func test_planner_gravity_matches_the_sim_with_instant_gravity_and_no_horizons() -> void:
	var sim := _sim(true, false)
	assert_lt(_worst_gap(sim), EPSILON, "instant gravity, horizons off: softened by body_radius²")


func test_planner_gravity_matches_the_sim_in_the_mixed_cases() -> void:
	assert_lt(_worst_gap(_sim(true, true)), EPSILON, "instant gravity, horizons on")
	assert_lt(_worst_gap(_sim(false, false)), EPSILON, "finite c, horizons off")
