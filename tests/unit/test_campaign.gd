extends TestCase
## Campaign data and setup: a level's rules reach the match on top of the chapter's, the shared
## config is never changed, and every level file is well formed.

const MATCH_SCENE := preload("res://src/game/match/match.tscn")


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


func test_a_level_sets_its_own_points_and_opponent() -> void:
	var campaign := _staged()
	var level := campaign.chapters[1].levels[0]
	var setup := MatchSetup.for_level(_base(), campaign, level)
	assert_eq(setup.mode, MatchSetup.Mode.CAMPAIGN)
	assert_eq(setup.config.points_to_win, 3)
	assert_true(setup.ai_profile == level.ai_profile)
	assert_true(setup.level == level)
	assert_eq(setup.human_holes(), PackedInt32Array([GravitySim.PLAYER]))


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
		_check_overrides(base, chapter.overrides, "chapter " + chapter.title)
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
			_check_overrides(base, level.overrides, where)


func test_the_file_check_catches_a_typo_and_a_wrong_type() -> void:
	_check_overrides(_base(), {"c_gravty": 12.0, "auto_serve": 1, "half_width": 5}, "staged")
	assert_eq(failures.size(), 2, "the typo and the int for a bool; an int for a float is fine")
	failures.clear()


func test_a_level_plays_as_a_match() -> void:
	var campaign := _campaign()
	var level := campaign.levels()[0]
	var node := MATCH_SCENE.instantiate() as Match
	node.setup = MatchSetup.for_level(_base(), campaign, level)
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	assert_eq(node.sim.cfg.points_to_win, level.points_to_win)
	node.free()


## Every key is a real SimConfig property, and every value has its type (an int may stand for a
## float). A typo would otherwise be dropped silently by `set`.
func _check_overrides(base: SimConfig, overrides: Dictionary, where: String) -> void:
	var types := {}
	for prop in base.get_property_list():
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			types[prop["name"]] = prop["type"]
	for key: Variant in overrides:
		var name := str(key)
		if not types.has(name):
			failures.append("%s: '%s' is not a SimConfig property" % [where, name])
			continue
		var want: int = types[name]
		var got := typeof(overrides[key])
		if got != want and not (want == TYPE_FLOAT and got == TYPE_INT):
			failures.append(
				"%s: '%s' should be %s, is %s" % [where, name, type_string(want), type_string(got)]
			)
