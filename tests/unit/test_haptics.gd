extends TestCase
## Haptics: the player feels their own plays and the points that matter, a light tick when the
## comet just slips past, and nothing at all when haptics are switched off.

const HAPTICS_SCENE := preload("res://src/game/haptics/game_haptics.tscn")

var _pulses: Array[int] = []
var _was_enabled := true


func _record(duration_ms: int, _amplitude: float) -> void:
	_pulses.append(duration_ms)


## Haptics node with a recording vibrate and the setting forced, so a developer's saved
## settings can't change the result. Pair with `_done()`, which restores the setting.
func _haptics(enabled: bool = true) -> GameHaptics:
	_pulses.clear()
	_was_enabled = Settings.haptics_enabled
	Settings.haptics_enabled = enabled
	var node := HAPTICS_SCENE.instantiate() as GameHaptics
	node.vibrate = _record
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	return node


func _done(node: GameHaptics) -> void:
	Settings.haptics_enabled = _was_enabled
	node.free()


func _free_sim() -> GravitySim:
	var sim := GravitySim.new(make_config(), 1.0 / 60.0)
	sim.comet.state = Comet.State.FREE
	return sim


func _near_distance(sim: GravitySim) -> float:
	var hole: BlackHole = sim.holes[GravitySim.PLAYER]
	return sim.cfg.horizon_radius(hole.mass) * sim.cfg.capture_factor * 3.0


func _place_comet(sim: GravitySim, distance: float) -> void:
	sim.comet.position = sim.holes[GravitySim.PLAYER].position + Vector2(distance, 0.0)


func test_player_feels_own_plays_but_not_the_ai_ones() -> void:
	var node := _haptics()
	var cfg := node.config
	Events.comet_swallowed.emit(GravitySim.OPPONENT)
	Events.comet_spat.emit(GravitySim.OPPONENT)
	assert_eq(_pulses.size(), 0, "AI swallow/spit is silent")
	Events.comet_swallowed.emit(GravitySim.PLAYER)
	Events.comet_spat.emit(GravitySim.PLAYER)
	assert_eq(_pulses, [cfg.swallow.duration_ms, cfg.spit.duration_ms] as Array[int])
	_done(node)


func test_goals_and_match_end_feel_different_for_win_and_loss() -> void:
	var node := _haptics()
	var cfg := node.config
	Events.goal_scored.emit(GravitySim.PLAYER)
	Events.goal_scored.emit(GravitySim.OPPONENT)
	Events.match_ended.emit(GravitySim.PLAYER)
	Events.match_ended.emit(GravitySim.OPPONENT)
	var expected: Array[int] = [
		cfg.goal_for.duration_ms,
		cfg.goal_against.duration_ms,
		cfg.match_won.duration_ms,
		cfg.match_lost.duration_ms,
	]
	assert_eq(_pulses, expected)
	assert_true(cfg.goal_for.duration_ms != cfg.goal_against.duration_ms, "goal for ≠ against")
	assert_true(cfg.match_won.duration_ms != cfg.match_lost.duration_ms, "win ≠ loss")
	_done(node)


func test_haptics_off_means_no_vibration() -> void:
	var node := _haptics(false)
	Events.comet_swallowed.emit(GravitySim.PLAYER)
	Events.goal_scored.emit(GravitySim.PLAYER)
	Events.match_ended.emit(GravitySim.PLAYER)
	var sim := _free_sim()
	_place_comet(sim, _near_distance(sim) * 0.5)
	node.update_from(sim)
	_place_comet(sim, _near_distance(sim) * 3.0)
	node.update_from(sim)
	assert_eq(_pulses.size(), 0, "setting off silences every event")
	_done(node)


func test_near_pass_is_felt_as_the_near_pass_pulse() -> void:
	var node := _haptics()
	var sim := _free_sim()
	_place_comet(sim, _near_distance(sim) * 0.5)
	node.update_from(sim)
	_place_comet(sim, _near_distance(sim) * 3.0)
	node.update_from(sim)
	assert_eq(_pulses, [node.config.near_pass.duration_ms] as Array[int])
	_done(node)


func test_near_pass_ticks_once_when_the_comet_escapes() -> void:
	var sim := _free_sim()
	var detector := NearPassDetector.new(GravitySim.PLAYER, 3.0, 1.3)
	var near := _near_distance(sim)
	_place_comet(sim, near * 3.0)
	assert_false(detector.update(sim), "far away: nothing")
	_place_comet(sim, near * 0.6)
	assert_false(detector.update(sim), "close: wait to see if it escapes")
	_place_comet(sim, near * 1.1)
	assert_false(detector.update(sim), "still inside the exit margin")
	_place_comet(sim, near * 2.0)
	assert_true(detector.update(sim), "escaped: tick")
	_place_comet(sim, near * 3.0)
	assert_false(detector.update(sim), "only once per pass")


func test_no_near_pass_tick_when_swallowed_or_after_own_spit() -> void:
	var sim := _free_sim()
	var detector := NearPassDetector.new(GravitySim.PLAYER, 3.0, 1.3)
	var near := _near_distance(sim)
	_place_comet(sim, near * 0.5)
	detector.update(sim)
	sim.comet.state = Comet.State.HELD  # swallowed instead of escaping
	assert_false(detector.update(sim))
	sim.comet.state = Comet.State.FREE
	_place_comet(sim, near * 2.0)
	assert_false(detector.update(sim), "a swallow is not a near miss")

	sim.comet.immune_hole = GravitySim.PLAYER  # comet leaving after the player's own spit
	sim.comet.immune_until = sim.time + 1.0
	_place_comet(sim, near * 0.5)
	detector.update(sim)
	_place_comet(sim, near * 2.0)
	assert_false(detector.update(sim), "own spit is not a near miss")


func test_versus_feels_both_players_plays_and_every_goal_as_a_goal_for() -> void:
	var node := _haptics()
	node.setup(PackedInt32Array([GravitySim.PLAYER, GravitySim.OPPONENT]))
	var cfg := node.config
	Events.comet_swallowed.emit(GravitySim.OPPONENT)
	Events.comet_spat.emit(GravitySim.OPPONENT)
	Events.goal_scored.emit(GravitySim.OPPONENT)
	var expected: Array[int] = [cfg.swallow.duration_ms, cfg.spit.duration_ms, cfg.goal_for.duration_ms]
	assert_eq(_pulses, expected, "the top player's plays are felt too")
	_done(node)


func test_versus_ticks_for_a_near_pass_at_either_hole() -> void:
	var node := _haptics()
	node.setup(PackedInt32Array([GravitySim.PLAYER, GravitySim.OPPONENT]))
	var sim := _free_sim()
	var top: BlackHole = sim.holes[GravitySim.OPPONENT]
	var near := sim.cfg.horizon_radius(top.mass) * sim.cfg.capture_factor * 3.0
	sim.comet.position = top.position + Vector2(near * 0.5, 0.0)
	node.update_from(sim)
	sim.comet.position = top.position + Vector2(near * 3.0, 0.0)
	node.update_from(sim)
	assert_eq(_pulses, [node.config.near_pass.duration_ms] as Array[int])
	_done(node)
