extends TestCase
## Fixed gravity wells: they pull the comet and dent the sheet, with no delay, and the level
## data hands them to the match.

const DT := 1.0 / 60.0
const HARD := preload("res://config/ai/hard.tres")
## Within this distance of a well the comet counts as orbiting it, and may do so this long in 30 s.
const ORBIT_ZONE := 1.5
const MAX_NEAR_SECONDS := 8.0


func _well(x: float, z: float, mass: float = 30.0) -> GravityWell:
	var w := GravityWell.new()
	w.position = Vector2(x, z)
	w.mass = mass
	return w


func _sim_with(wells: Array[GravityWell]) -> GravitySim:
	var cfg := make_config()
	cfg.wells = wells
	var sim := GravitySim.new(cfg, DT)
	for _i in 60:
		for hole in sim.holes:
			hole.record()
	return sim


func _fly(sim: GravitySim, from: Vector2, velocity: Vector2, ticks: int) -> void:
	sim.comet.state = Comet.State.FREE
	sim.comet.position = from
	sim.comet.velocity = velocity
	for _i in ticks:
		sim.step(DT)


func test_a_comet_passing_a_well_is_deflected_toward_it() -> void:
	var bare := _sim_with([])
	var with_well := _sim_with([_well(2.0, 0.5)])
	_fly(bare, Vector2(-1.0, 3.0), Vector2(0.0, -5.0), 30)
	_fly(with_well, Vector2(-1.0, 3.0), Vector2(0.0, -5.0), 30)
	assert_gt(with_well.comet.position.x - bare.comet.position.x, 0.05, "bent toward +x, where the well is")


func test_the_well_adds_exactly_its_own_undelayed_pull() -> void:
	var sim := _sim_with([_well(2.0, 0.5)])
	var p := Vector2(-3.0, 0.5)
	var added := sim.acceleration_at(p) - _sim_with([]).acceleration_at(p)
	var expected := GravitySim.pull(p, Vector3(2.0, 0.5, 30.0), sim.cfg.g_constant, 0.4 * 0.4)
	assert_almost(added.x, expected.x, 1e-5)
	assert_almost(added.y, expected.y, 1e-5)


func test_a_close_pass_stays_finite() -> void:
	var sim := _sim_with([_well(0.0, 0.0)])
	var a := sim.acceleration_at(Vector2.ZERO)
	assert_true(is_finite(a.x) and is_finite(a.y), "softened at the centre")


func test_an_empty_well_list_changes_nothing() -> void:
	var untouched := _sim_with([])
	var cfg := make_config()
	cfg.wells = []
	var explicit := GravitySim.new(cfg, DT)
	for _i in 60:
		for hole in explicit.holes:
			hole.record()
	_fly(untouched, Vector2(-1.0, 3.0), Vector2(1.0, -5.0), 120)
	_fly(explicit, Vector2(-1.0, 3.0), Vector2(1.0, -5.0), 120)
	assert_eq(untouched.comet.position, explicit.comet.position)
	assert_eq(untouched.comet.velocity, explicit.comet.velocity)
	assert_eq(untouched.sheet_height(Vector2(1.0, 0.0)), explicit.sheet_height(Vector2(1.0, 0.0)))


func test_the_sheet_is_lower_at_a_well_than_beside_it() -> void:
	var sim := _sim_with([_well(2.5, 0.0)])
	var bare := _sim_with([])
	var at_well := sim.sheet_height(Vector2(2.5, 0.0))
	assert_lt(at_well, sim.sheet_height(Vector2(2.5, 2.0)), "deeper at the well than 2 units away")
	assert_lt(at_well, bare.sheet_height(Vector2(2.5, 0.0)) - 0.1, "and deeper than without it")


func test_the_planner_plans_legal_targets_around_wells() -> void:
	var wells: Array[GravityWell] = [_well(1.0, -2.0, 40.0), _well(-2.0, -3.0, 40.0)]
	for i in PlannerScenarios.COUNT:
		var sim := PlannerScenarios.build(i)
		sim.cfg.wells = wells
		var ai := PlannerAI.new(HARD, GravitySim.OPPONENT, 1)
		var target := ai.plan(sim)
		assert_true(is_finite(target.x) and is_finite(target.y), "scenario %d: finite" % i)
		assert_true(absf(target.x) <= sim.cfg.half_width + 0.01, "scenario %d: inside the walls" % i)


func test_the_planner_sees_a_well_in_the_comets_path() -> void:
	var differs := 0
	for i in PlannerScenarios.COUNT:
		var bare := PlannerScenarios.build(i)
		var walled := PlannerScenarios.build(i)
		walled.cfg.wells = [_well(bare.comet.position.x, bare.comet.position.y - 1.5, 60.0)]
		var profile := HARD
		var a := PlannerAI.new(profile, GravitySim.OPPONENT, 1).plan(bare)
		var b := PlannerAI.new(profile, GravitySim.OPPONENT, 1).plan(walled)
		if a.distance_to(b) > 1e-4:
			differs += 1
	assert_gt(differs, 0, "a heavy well on the comet's line changes some plan")


## Without any player input, a served comet only passes by each well: none traps it in an
## orbit. (Without a player the comet can still bounce between the holes for a long time, with
## or without wells, so this measures time spent near a well, not goals.)
func test_a_served_comet_does_not_orbit_a_well_forever() -> void:
	var campaign := load("res://config/campaign/campaign.tres") as CampaignDef
	var base := load("res://config/default_sim_config.tres") as SimConfig
	for level in campaign.levels():
		if level.wells.is_empty():
			continue
		for seed_value in [1, 2, 3, 4]:
			var setup := MatchSetup.for_level(base, campaign, level)
			setup.config.rng_seed = seed_value
			var sim := GravitySim.new(setup.config, DT)
			var ai := PlannerAI.new(level.ai_profile, GravitySim.OPPONENT, seed_value)
			ai.attach(sim)
			var near_ticks := 0
			for _i in int(30.0 / DT):
				ai.update(sim)
				sim.step(DT)
				if sim.comet.state != Comet.State.FREE:
					continue
				for w in sim.cfg.wells:
					if sim.comet.position.distance_to(w.position) < ORBIT_ZONE:
						near_ticks += 1
			assert_lt(
				float(near_ticks) * DT,
				MAX_NEAR_SECONDS,
				"%s seed %d: time near a well" % [level.id, seed_value]
			)
