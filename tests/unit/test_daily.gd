extends TestCase
## The daily anomaly: which anomaly a day holds, how a daily match is set up, and that every
## anomaly in the pool is well formed and plays (the comet keeps coming back).

const DT := 1.0 / 60.0
## Sim seconds of AI vs AI per anomaly.
const AI_RUN_SECONDS := 60.0


func _base() -> SimConfig:
	return load("res://config/default_sim_config.tres") as SimConfig


func _real() -> DailyDef:
	return load("res://config/daily/daily.tres") as DailyDef


func _pool(size: int) -> DailyDef:
	var def := DailyDef.new()
	for i in size:
		var level := LevelDef.new()
		level.id = StringName("a%d" % i)
		def.anomalies.append(level)
	return def


func test_a_day_always_holds_the_same_anomaly() -> void:
	var first := _pool(7)
	var second := _pool(7)
	for day in 200:
		assert_eq(first.for_day(day).id, second.for_day(day).id, "day %d" % day)
		assert_eq(first.for_day(day).id, first.for_day(day).id, "day %d asked twice" % day)


func test_every_anomaly_comes_once_per_cycle() -> void:
	for size in [1, 3, 4, 9]:
		var def := _pool(size)
		for cycle in 40:
			var seen := {}
			for day in range(cycle * size, (cycle + 1) * size):
				seen[def.for_day(day).id] = true
			assert_eq(seen.size(), size, "pool of %d, cycle %d" % [size, cycle])


func test_a_cycle_never_starts_with_the_anomaly_the_last_one_ended_on() -> void:
	for size in [3, 4, 9]:
		var def := _pool(size)
		for day in range(1, 3000):
			assert_true(
				def.for_day(day).id != def.for_day(day - 1).id, "pool of %d, day %d repeats" % [size, day]
			)


func test_the_order_changes_from_cycle_to_cycle() -> void:
	var def := _pool(9)
	var orders := {}
	for cycle in 20:
		var order := []
		for day in range(cycle * 9, (cycle + 1) * 9):
			order.append(def.for_day(day).id)
		orders[order] = true
	assert_gt(orders.size(), 15, "20 cycles should not replay a handful of orders")


func test_every_anomaly_in_the_pool_is_well_formed() -> void:
	var def := _real()
	var ids := {}
	assert_gt(def.anomalies.size(), 2, "enough anomalies to never repeat back to back")
	for day in def.anomalies.size():
		var level := def.for_day(day)
		var where := "anomaly %s" % level.id
		assert_true(String(level.id).begins_with("daily_"), "%s: id" % where)
		assert_false(ids.has(level.id), "%s: ids are unique" % where)
		ids[level.id] = true
		var cfg := MatchSetup.daily(_base(), def, day).config
		_append_errors(LevelChecks.errors(_base(), level, cfg), where)
		assert_false(level.overrides.is_empty() and level.wells.is_empty(), "%s: changes something" % where)


func test_a_daily_match_seeds_its_serves_from_the_day() -> void:
	var setup := MatchSetup.daily(_base(), _real(), 20803)
	assert_eq(setup.mode, MatchSetup.Mode.DAILY)
	assert_eq(setup.day, 20803)
	assert_eq(setup.config.rng_seed, 20804)
	assert_eq(MatchSetup.daily(_base(), _real(), 20804).config.rng_seed, 20805)
	assert_true(setup.level == _real().for_day(20803))
	assert_eq(setup.config.points_to_win, setup.level.points_to_win)
	assert_true(setup.ai_profile == setup.level.ai_profile)
	assert_eq(setup.human_holes(), PackedInt32Array([GravitySim.PLAYER]))
	assert_eq(setup.exit_scene(), MatchSetup.MENU_SCENE)
	assert_eq(_base().rng_seed, 0, "the shared default keeps its random seed")


func test_a_daily_match_has_the_same_serves_for_everyone() -> void:
	var serves := []
	for _player in 2:
		var sim := GravitySim.new(MatchSetup.daily(_base(), _real(), 5).config, DT)
		for _i in 120:
			sim.step(DT)
		serves.append(sim.comet.velocity)
	assert_eq(serves[0], serves[1])
	assert_true(serves[0] != Vector2.ZERO, "the comet was served")


func test_the_physics_lab_does_not_reach_the_daily_anomaly() -> void:
	var lab_c := Settings.c_gravity
	var lab_on := Settings.physics_lab
	var lab_points := Settings.points_to_win
	Settings.physics_lab = true
	Settings.c_gravity = 29.0
	Settings.points_to_win = 2
	var level := _real().for_day(0)
	var cfg := MatchSetup.daily(_base(), _real(), 0).config
	var expected := _base().with_overrides(level.overrides)
	assert_almost(cfg.c_gravity, expected.c_gravity, 0.0, "the anomaly's c, not the lab slider")
	assert_eq(cfg.points_to_win, level.points_to_win)
	Settings.physics_lab = lab_on
	Settings.c_gravity = lab_c
	Settings.points_to_win = lab_points


func test_today_is_a_utc_day_number() -> void:
	var days := MatchSetup.today()
	var now := Time.get_unix_time_from_system()
	assert_true(float(days) * 86400.0 <= now and now < float(days + 1) * 86400.0)


## A minute of AI vs AI on every anomaly: if a rule trapped the comet in a well or flung it out
## for good, it would stop crossing the field. (A finished match is no test: two AIs defend well
## enough that even the default rules take minutes per goal.)
func test_the_comet_keeps_coming_back_in_every_anomaly() -> void:
	var def := _real()
	var normal := load("res://config/ai/normal.tres") as AIProfile
	for day in def.anomalies.size():
		var level := def.for_day(day)
		var cfg := MatchSetup.daily(_base(), def, day).config
		var sim := GravitySim.new(cfg, DT)
		var ais: Array[PlannerAI] = [
			PlannerAI.new(normal, GravitySim.PLAYER, 1), PlannerAI.new(normal, GravitySim.OPPONENT, 2)
		]
		for ai in ais:
			ai.attach(sim)
		var crossings := 0
		var last_side := 0.0
		var lost := false
		for _tick in int(AI_RUN_SECONDS / DT):
			for ai in ais:
				ai.update(sim)
			sim.step(DT)
			var at := sim.comet.position
			lost = (
				lost
				or not at.is_finite()
				or absf(at.x) > cfg.half_width + 1.0
				or absf(at.y) > cfg.goal_z + 1.0
			)
			if sim.comet.state == Comet.State.FREE:
				var side := signf(at.y)
				if side != 0.0 and last_side != 0.0 and side != last_side:
					crossings += 1
				last_side = side if side != 0.0 else last_side
		assert_false(lost, "%s: the comet left the field" % level.id)
		assert_gt(crossings + sim.score[0] + sim.score[1], 10.0, "%s: the comet kept crossing" % level.id)


func _append_errors(errors: PackedStringArray, where: String) -> void:
	for error in errors:
		failures.append("%s: %s" % [where, error])
