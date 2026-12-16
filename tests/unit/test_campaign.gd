extends TestCase
## Campaign data and setup: a level's rules reach the match on top of the chapter's, the shared
## config is never changed, and every level file is well formed.

const MATCH_SCENE := preload("res://src/game/match/match.tscn")
## A well is at least this far from the serve point (the centre), so a serve isn't swallowed.
const MIN_WELL_SERVE_DISTANCE := 1.5


func _base() -> SimConfig:
	return load("res://config/default_sim_config.tres") as SimConfig


func _campaign() -> CampaignDef:
	return load("res://config/campaign/campaign.tres") as CampaignDef


## A two-chapter campaign: chapter A (c = 20) with levels a1 (no change) and a2 (c = 12,
## g = 2), chapter B with level b1.
func _staged() -> CampaignDef:
	var a := ChapterDef.new()
	a.overrides = {"c_gravity": 20.0}
	a.levels = [_level(&"a1", {}), _level(&"a2", {"c_gravity": 12.0, "g_constant": 2.0})]
	var b := ChapterDef.new()
	b.levels = [_level(&"b1", {})]
	var campaign := CampaignDef.new()
	campaign.chapters = [a, b]
	return campaign


func _level(id: StringName, overrides: Dictionary) -> LevelDef:
	var level := LevelDef.new()
	level.id = id
	level.overrides = overrides
	level.points_to_win = 3
	level.ai_profile = load("res://config/ai/easy.tres") as AIProfile
	return level


func test_overrides_change_a_copy_and_leave_the_base_alone() -> void:
	var base := _base()
	var c_before := base.c_gravity
	var cfg := base.with_overrides({"c_gravity": 25.0, "points_to_win": 2})
	assert_almost(cfg.c_gravity, 25.0)
	assert_eq(cfg.points_to_win, 2)
	assert_almost(base.c_gravity, c_before, 0.0, "shared config keeps its c")


func test_a_level_changes_apply_on_top_of_its_chapters() -> void:
	var campaign := _staged()
	var a1 := campaign.chapters[0].levels[0]
	var a2 := campaign.chapters[0].levels[1]
	assert_almost(MatchSetup.for_level(_base(), campaign, a1).config.c_gravity, 20.0, 0.0, "chapter c")
	var cfg := MatchSetup.for_level(_base(), campaign, a2).config
	assert_almost(cfg.c_gravity, 12.0, 0.0, "the level wins over its chapter")
	assert_almost(cfg.g_constant, 2.0)
	assert_almost(cfg.spit_speed, _base().spit_speed, 0.0, "everything else is the default")


func test_levels_are_numbered_by_chapter_and_position() -> void:
	var campaign := _staged()
	assert_eq(campaign.number_of(campaign.chapters[0].levels[1]), "1.2")
	assert_eq(campaign.number_of(campaign.chapters[1].levels[0]), "2.1")
	assert_eq(campaign.number_of(_level(&"elsewhere", {})), "")


func test_a_level_sets_its_own_points_and_opponent() -> void:
	var campaign := _staged()
	var level := campaign.chapters[1].levels[0]
	var setup := MatchSetup.for_level(_base(), campaign, level)
	assert_eq(setup.mode, MatchSetup.Mode.CAMPAIGN)
	assert_eq(setup.config.points_to_win, 3)
	assert_true(setup.ai_profile == level.ai_profile)
	assert_true(setup.level == level)
	assert_eq(setup.human_holes(), PackedInt32Array([GravitySim.PLAYER]))


func test_a_campaign_level_leaves_for_level_select_and_other_matches_for_the_menu() -> void:
	var level := MatchSetup.CAMPAIGN.levels()[0]
	var setup := MatchSetup.campaign_level(level)
	assert_eq(setup.mode, MatchSetup.Mode.CAMPAIGN)
	assert_true(setup.level == level)
	assert_eq(setup.exit_scene(), MatchSetup.CAMPAIGN_SCREEN_SCENE)
	assert_eq(MatchSetup.from_settings().exit_scene(), MatchSetup.MENU_SCENE)


func test_the_physics_lab_does_not_reach_a_level() -> void:
	var lab_c := Settings.c_gravity
	var lab_on := Settings.physics_lab
	Settings.physics_lab = true
	Settings.c_gravity = 29.0
	var campaign := _staged()
	var cfg := MatchSetup.for_level(_base(), campaign, campaign.chapters[1].levels[0]).config
	assert_almost(cfg.c_gravity, _base().c_gravity, 0.0, "the level's c, not the lab slider")
	Settings.physics_lab = lab_on
	Settings.c_gravity = lab_c


func test_levels_run_in_campaign_order_across_chapters() -> void:
	var campaign := _staged()
	var ids := []
	for level in campaign.levels():
		ids.append(level.id)
	assert_eq(ids, [&"a1", &"a2", &"b1"])
	assert_true(campaign.next_level(campaign.levels()[1]) == campaign.levels()[2], "into the next chapter")
	assert_true(campaign.next_level(campaign.levels()[2]) == null, "none after the last")
	assert_true(campaign.chapter_of(campaign.levels()[2]) == campaign.chapters[1])


func test_every_level_file_is_well_formed() -> void:
	var campaign := _campaign()
	var base := _base()
	var ids := {}
	assert_gt(campaign.levels().size(), 0, "the campaign has levels")
	for chapter in campaign.chapters:
		assert_true(chapter.title != "", "chapter has a title")
		_append_errors(base.override_errors(chapter.overrides), "chapter " + chapter.title)
		for level in chapter.levels:
			var where := "level %s" % level.id
			assert_true(level.id != &"", "level has an id")
			assert_false(ids.has(level.id), "%s: ids are unique" % where)
			ids[level.id] = true
			assert_true(level.title != "" and level.intro != "", "%s: title and intro" % where)
			assert_true(level.ai_profile != null, "%s: has an opponent" % where)
			assert_gt(level.points_to_win, 0, where)
			assert_eq(level.star_goals.size(), 3, "%s: three star goals" % where)
			for goal in level.star_goals:
				assert_true(goal != null and goal.label != "", "%s: every goal has a label" % where)
			_append_errors(base.override_errors(level.overrides), where)
			_append_errors(_well_errors(MatchSetup.for_level(base, campaign, level).config), where)


func test_override_errors_catch_a_typo_and_a_wrong_type() -> void:
	var errors := _base().override_errors({"c_gravty": 12.0, "auto_serve": 1, "half_width": 5})
	assert_eq(errors.size(), 2, "the typo and the int for a bool; an int for a float is fine")
	assert_true(errors[0].contains("c_gravty"), "names the typo")
	assert_true(errors[1].contains("auto_serve"), "names the wrong type")
	assert_eq(_base().override_errors({"c_gravity": 12.0, "points_to_win": 3}).size(), 0, "good ones pass")


func test_override_errors_reject_wells() -> void:
	var errors := _base().override_errors({"wells": []})
	assert_eq(errors.size(), 1, "wells belong on LevelDef.wells")


func test_a_bad_override_is_skipped_and_the_good_ones_still_apply() -> void:
	var base := _base()
	var well: Array[GravityWell] = [GravityWell.new()]
	var cfg := base.with_overrides({"points_to_win": 2.5, "wells": well, "g_constant": 2.0})
	assert_almost(cfg.g_constant, 2.0, 0.0, "the good key applies")
	assert_eq(cfg.points_to_win, base.points_to_win, "a float for an int is not assigned")
	assert_eq(cfg.wells.size(), 0, "wells cannot come in through overrides")


func test_for_level_copies_the_levels_wells_into_the_config() -> void:
	var level := _level(&"w", {})
	var well := GravityWell.new()
	well.position = Vector2(2.0, 0.0)
	level.wells = [well]
	var campaign := CampaignDef.new()
	var chapter := ChapterDef.new()
	chapter.levels = [level]
	campaign.chapters = [chapter]
	var cfg := MatchSetup.for_level(_base(), campaign, level).config
	assert_eq(cfg.wells.size(), 1)
	assert_true(cfg.wells[0] == well, "the same well")
	assert_eq(_base().wells.size(), 0, "the shared base keeps none")


func test_the_well_check_flags_an_illegal_well() -> void:
	for spot: Vector2 in [
		Vector2(9.0, 0.0),  # outside the walls
		Vector2(0.0, -2.5),  # inside the opponent's zone
		Vector2(0.0, 4.0),  # inside the player's zone
		Vector2(0.5, 0.5),  # too close to the serve
	]:
		var cfg := _base().duplicate() as SimConfig
		var well := GravityWell.new()
		well.position = spot
		cfg.wells = [well]
		assert_eq(_well_errors(cfg).size(), 1, "%s is illegal" % spot)
	var crowded := _base().duplicate() as SimConfig
	var crowd: Array[GravityWell] = []
	for i in SpacetimeGrid.MAX_WELLS + 1:
		var w := GravityWell.new()
		w.position = Vector2(-3.0 + float(i) * 1.5, 2.0)
		crowd.append(w)
	crowded.wells = crowd  # assign: `duplicate()` shares the base's array
	assert_eq(_well_errors(crowded).size(), 1, "more wells than the grid shader draws")
	var legal := _base().duplicate() as SimConfig
	var ok := GravityWell.new()
	ok.position = Vector2(2.5, 0.0)
	legal.wells = [ok]
	assert_eq(_well_errors(legal).size(), 0, "a well in the neutral band is legal")


func test_the_campaign_has_three_chapters_and_twelve_levels() -> void:
	var campaign := _campaign()
	assert_eq(campaign.chapters.size(), 3)
	assert_eq(campaign.levels().size(), 12)


func test_every_level_starts_with_a_win_goal_and_asks_for_a_possible_margin() -> void:
	for level in _campaign().levels():
		var where := "level %s" % level.id
		assert_eq(level.star_goals[0].kind, StarGoal.Kind.WIN, "%s: goal 1 is the win" % where)
		for goal in level.star_goals:
			if goal.kind == StarGoal.Kind.MARGIN:
				assert_true(goal.amount <= level.points_to_win, "%s: margin %s" % [where, goal.label])


func test_no_capture_goals_only_where_the_comet_can_be_captured() -> void:
	var campaign := _campaign()
	for level in campaign.levels():
		var cfg := MatchSetup.for_level(_base(), campaign, level).config
		for goal in level.star_goals:
			if goal.kind == StarGoal.Kind.MAX_CAPTURES:
				assert_true(cfg.horizons, "level %s: a capture limit needs horizons" % level.id)


func test_finite_gravity_in_every_level_is_fast_enough_for_the_history() -> void:
	var campaign := _campaign()
	var c_min := (load("res://config/match_options.tres") as MatchOptions).c_min
	for level in campaign.levels():
		var cfg := MatchSetup.for_level(_base(), campaign, level).config
		if cfg.instant_gravity:
			continue
		var diagonal := Vector2(2.0 * cfg.half_width, 2.0 * cfg.goal_z).length()
		assert_true(cfg.c_gravity >= c_min, "level %s: c %s" % [level.id, cfg.c_gravity])
		assert_lt(diagonal / cfg.c_gravity, cfg.history_seconds, "level %s: farthest delay" % level.id)


func test_a_horizons_off_chapter_and_instant_gravity_reach_the_levels() -> void:
	var campaign := _campaign()
	var newton := MatchSetup.for_level(_base(), campaign, campaign.chapters[0].levels[0]).config
	assert_true(newton.instant_gravity and not newton.horizons, "Newton: instant, no horizons")
	var speed := MatchSetup.for_level(_base(), campaign, campaign.chapters[1].levels[0]).config
	assert_true(not speed.instant_gravity and not speed.horizons, "Speed limit: finite c, no horizons")
	var last := MatchSetup.for_level(_base(), campaign, campaign.levels()[11]).config
	assert_true(not last.instant_gravity and last.horizons, "Horizons: the full game")


func _finished(player: int, opponent: int, captures: int) -> GravitySim:
	var sim := GravitySim.new(make_config(), 1.0 / 60.0)
	sim.score = PackedInt32Array([player, opponent])
	sim.captures = PackedInt32Array([captures, 0])
	sim.is_over = true
	return sim


## Goals WIN, MARGIN 3 and MAX_CAPTURES 0, as on level 3.2.
func _goal_level() -> LevelDef:
	var level := _level(&"goals", {})
	for spec: Array in [[StarGoal.Kind.WIN, 0], [StarGoal.Kind.MARGIN, 3], [StarGoal.Kind.MAX_CAPTURES, 0]]:
		var goal := StarGoal.new()
		goal.kind = spec[0]
		goal.amount = spec[1]
		goal.label = "goal"
		level.star_goals.append(goal)
	return level


func test_a_loss_earns_no_stars() -> void:
	assert_eq(_goal_level().stars_earned(_finished(2, 5, 0)), 0)


func test_a_close_win_with_a_capture_earns_win_and_margin_only() -> void:
	assert_eq(_goal_level().stars_earned(_finished(5, 2, 1)), 0b011)


func test_a_win_without_captures_by_enough_earns_every_star() -> void:
	assert_eq(_goal_level().stars_earned(_finished(5, 0, 0)), 0b111)


func test_a_narrow_win_without_captures_misses_the_margin() -> void:
	assert_eq(_goal_level().stars_earned(_finished(5, 3, 0)), 0b101)


func test_a_match_in_progress_earns_nothing() -> void:
	var sim := _finished(5, 0, 0)
	sim.is_over = false
	assert_eq(_goal_level().stars_earned(sim), 0)


func test_a_capture_counts_for_the_capturing_hole() -> void:
	var sim := GravitySim.new(make_config(), 1.0 / 60.0)
	sim.holes[1].position = Vector2(5.0, -8.5)
	sim.holes[1].target = sim.holes[1].position
	for _i in 240:
		sim.holes[0].record()
		sim.holes[1].record()
	sim.comet.state = Comet.State.FREE
	sim.comet.position = sim.holes[0].position + Vector2(0.0, -0.2)
	sim.comet.velocity = Vector2(0.0, 1.0)
	sim.step(1.0 / 60.0)
	assert_eq(sim.captures, PackedInt32Array([1, 0]))


func test_a_level_plays_as_a_match() -> void:
	var campaign := _campaign()
	var level := campaign.levels()[0]
	var node := MATCH_SCENE.instantiate() as Match
	node.setup = MatchSetup.for_level(_base(), campaign, level)
	node.setup.intro_seen = true  # an intro card would pause the tree and leave it paused
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	assert_eq(node.sim.cfg.points_to_win, level.points_to_win)
	node.free()


## A well sits inside the field, between the hole zones, clear of the serve point, and a level
## has no more than the grid shader draws.
func _well_errors(cfg: SimConfig) -> PackedStringArray:
	var errors := PackedStringArray()
	if cfg.wells.size() > SpacetimeGrid.MAX_WELLS:
		errors.append("%d wells, at most %d" % [cfg.wells.size(), SpacetimeGrid.MAX_WELLS])
	for w in cfg.wells:
		var p := w.position
		if absf(p.x) >= cfg.half_width or absf(p.y) >= cfg.goal_z:
			errors.append("well %s is outside the field" % p)
		if p.y >= cfg.player_zone.x or p.y <= cfg.ai_zone.y:
			errors.append("well %s is inside a hole's zone" % p)
		if p.length() < MIN_WELL_SERVE_DISTANCE:
			errors.append("well %s is too close to the serve point" % p)
	return errors


func _append_errors(errors: PackedStringArray, where: String) -> void:
	for error in errors:
		failures.append("%s: %s" % [where, error])
