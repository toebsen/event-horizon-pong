extends TestCase
## Match setup: the player's rules reach the simulation without touching the shared config,
## and the slowest gravity the settings offer still fits in the recorded history.

const MATCH_SCENE := preload("res://src/game/match/match.tscn")
const SETTINGS_SCRIPT := preload("res://src/autoload/settings.gd")
const TEST_CFG := "user://test_settings.cfg"


func _base() -> SimConfig:
	return load("res://config/default_sim_config.tres") as SimConfig


func _fresh_settings() -> Node:
	return SETTINGS_SCRIPT.new() as Node


func test_rules_override_a_copy_and_leave_the_base_alone() -> void:
	var base := _base()
	var c_before := base.c_gravity
	var points_before := base.points_to_win
	var rules := MatchRules.new()
	rules.points_to_win = 3
	rules.c_gravity = 25.0
	var cfg := rules.apply_to(base)
	assert_eq(cfg.points_to_win, 3)
	assert_almost(cfg.c_gravity, 25.0)
	assert_true(cfg != base, "a copy")
	assert_almost(base.c_gravity, c_before, 0.0, "shared config keeps its c")
	assert_eq(base.points_to_win, points_before, "shared config keeps its points")


func test_empty_rules_keep_the_config_values() -> void:
	var base := _base()
	var cfg := MatchRules.new().apply_to(base)
	assert_almost(cfg.c_gravity, base.c_gravity)
	assert_eq(cfg.points_to_win, base.points_to_win)


func test_a_rules_c_changes_how_late_gravity_arrives() -> void:
	var rules := MatchRules.new()
	rules.c_gravity = 30.0
	var sim := GravitySim.new(rules.apply_to(make_config()), 1.0 / 60.0)
	assert_almost(sim.cfg.c_gravity, 30.0)


func test_slowest_offered_c_fits_in_the_hole_history() -> void:
	var options := load("res://config/match_options.tres") as MatchOptions
	var cfg := _base()
	var diagonal := Vector2(2.0 * cfg.half_width, 2.0 * cfg.goal_z).length()
	assert_lt(diagonal / options.c_min, cfg.history_seconds, "longest delay is recorded")
	assert_gt(options.c_min, cfg.player_speed, "holes never outrun gravity")
	assert_gt(options.c_max, options.c_min)


func test_lab_off_ignores_the_slider_value() -> void:
	var settings := _fresh_settings()
	settings.set("c_gravity", 27.0)
	settings.set("physics_lab", false)
	var rules := settings.call("match_rules") as MatchRules
	assert_almost(rules.apply_to(_base()).c_gravity, _base().c_gravity, 0.0, "lab off: config c")
	settings.set("physics_lab", true)
	rules = settings.call("match_rules") as MatchRules
	assert_almost(rules.apply_to(_base()).c_gravity, 27.0, 0.0, "lab on: slider c")
	settings.free()


func test_switching_the_lab_on_keeps_the_games_c_until_the_slider_moves() -> void:
	var settings := _fresh_settings()
	settings.set("physics_lab", true)
	var rules := settings.call("match_rules") as MatchRules
	assert_almost(
		rules.apply_to(_base()).c_gravity, _base().c_gravity, 0.0, "same gravity as with the lab off"
	)
	settings.free()


func test_an_old_settings_file_loads_with_defaults() -> void:
	var old := ConfigFile.new()
	old.set_value("game", "difficulty", "hard")
	old.set_value("game", "haptics", false)
	old.save(TEST_CFG)
	var settings := _fresh_settings()
	settings.call("load_settings", TEST_CFG)
	assert_eq(settings.get("difficulty"), "hard")
	assert_eq(settings.get("haptics_enabled"), false)
	assert_eq(settings.get("points_to_win"), _base().points_to_win, "new key keeps its default")
	assert_eq(settings.get("physics_lab"), false)
	settings.free()
	DirAccess.remove_absolute(TEST_CFG)


func test_settings_round_trip_and_clamp_a_hand_edited_c() -> void:
	var settings := _fresh_settings()
	settings.set("points_to_win", 11)
	settings.set("physics_lab", true)
	settings.set("c_gravity", 22.0)
	settings.call("save_settings", TEST_CFG)
	var loaded := _fresh_settings()
	loaded.call("load_settings", TEST_CFG)
	assert_eq(loaded.get("points_to_win"), 11)
	assert_eq(loaded.get("physics_lab"), true)
	assert_almost(loaded.get("c_gravity"), 22.0)
	var edited := ConfigFile.new()
	edited.set_value("match", "c_gravity", 0.5)
	edited.save(TEST_CFG)
	loaded.call("load_settings", TEST_CFG)
	assert_almost(loaded.get("c_gravity"), Settings.OPTIONS.c_min, 0.0, "clamped into the offered range")
	settings.free()
	loaded.free()
	DirAccess.remove_absolute(TEST_CFG)


func test_vs_ai_setup_has_one_human_and_a_copied_config() -> void:
	var setup := MatchSetup.vs_ai(_base(), MatchRules.new(), Settings.ai_profile())
	assert_eq(setup.human_holes(), PackedInt32Array([GravitySim.PLAYER]))
	assert_true(setup.config != _base(), "never the shared resource")
	assert_true(setup.ai_profile != null)


func test_the_match_plays_the_setup_it_was_given() -> void:
	var rules := MatchRules.new()
	rules.points_to_win = 3
	var setup := MatchSetup.vs_ai(_base(), rules, load("res://config/ai/easy.tres") as AIProfile)
	var node := MATCH_SCENE.instantiate() as Match
	node.setup = setup
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	assert_true(node.sim.cfg == setup.config, "sim runs the setup's config")
	assert_eq(node.sim.cfg.points_to_win, 3)
	assert_eq(
		(node.find_child("TargetLabel", true, false) as Label).text,
		"first to 3 · Easy",
		"and the HUD says so"
	)
	node.free()


func test_a_match_opened_directly_plays_the_saved_settings() -> void:
	var node := MATCH_SCENE.instantiate() as Match
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	assert_true(node.setup != null, "falls back to the saved settings")
	assert_eq(node.sim.cfg.points_to_win, Settings.points_to_win)
	node.free()
