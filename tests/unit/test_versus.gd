extends TestCase
## Local versus: two people on one phone. Both holes play by the same rules, each person has
## their own keys and share of the screen, and no AI moves the top hole.

const MATCH_SCENE := preload("res://src/game/match/match.tscn")


func _base() -> SimConfig:
	return load("res://config/default_sim_config.tres") as SimConfig


func _versus() -> MatchSetup:
	return MatchSetup.versus(_base(), MatchRules.new())


func test_both_holes_get_the_same_top_speed_and_zone_depth() -> void:
	var sim := GravitySim.new(_versus().config, 1.0 / 60.0)
	var bottom: BlackHole = sim.holes[GravitySim.PLAYER]
	var top: BlackHole = sim.holes[GravitySim.OPPONENT]
	assert_almost(top.max_speed, bottom.max_speed, 0.0, "same top speed")
	assert_almost(top.zone.y - top.zone.x, bottom.zone.y - bottom.zone.x, 0.0001, "same zone depth")
	assert_almost(top.zone.x, -bottom.zone.y, 0.0001, "zones mirror each other")
	assert_almost(top.position.y, -bottom.position.y, 0.0001, "start mirrored")


func test_mirrored_holes_move_as_mirror_images() -> void:
	var sim := GravitySim.new(_versus().config, 1.0 / 60.0)
	sim.holes[GravitySim.PLAYER].target = Vector2(3.0, 4.0)
	sim.holes[GravitySim.OPPONENT].target = Vector2(-3.0, -4.0)
	for _i in 40:
		sim.step(1.0 / 60.0)
	var bottom: BlackHole = sim.holes[GravitySim.PLAYER]
	var top: BlackHole = sim.holes[GravitySim.OPPONENT]
	assert_almost(top.position.x, -bottom.position.x, 0.001)
	assert_almost(top.position.y, -bottom.position.y, 0.001)


func test_the_shared_config_is_not_mirrored_for_solo_play() -> void:
	var base := _base()
	var speed := base.ai_speed
	var zone := base.ai_zone
	_versus()
	assert_almost(base.ai_speed, speed, 0.0, "AI hole keeps its own speed outside versus")
	assert_eq(base.ai_zone, zone)


func test_each_player_has_their_own_keys_and_half() -> void:
	var setup := _versus()
	assert_eq(setup.human_holes(), PackedInt32Array([GravitySim.PLAYER, GravitySim.OPPONENT]))
	var bottom := setup.control_actions(GravitySim.PLAYER)
	var top := setup.control_actions(GravitySim.OPPONENT)
	var bottom_keys := _keys(bottom)
	var top_keys := _keys(top)
	assert_gt(bottom_keys.size(), 4.0, "arrows and a spit key")
	assert_gt(top_keys.size(), 4.0, "WASD and a spit key")
	for key in bottom_keys:
		assert_false(key in top_keys, "key %d drives only one player" % key)
	var bottom_half := setup.touch_region(GravitySim.PLAYER)
	var top_half := setup.touch_region(GravitySim.OPPONENT)
	assert_false(bottom_half.intersects(top_half), "halves do not overlap")
	assert_gt(bottom_half.position.y, top_half.position.y, "player 1 is on the bottom")


func test_solo_play_listens_to_the_whole_screen_and_all_keys() -> void:
	var setup := MatchSetup.vs_ai(_base(), MatchRules.new(), Settings.ai_profile())
	assert_eq(setup.touch_region(GravitySim.PLAYER), Rect2(0.0, 0.0, 1.0, 1.0))
	var solo := _keys(setup.control_actions(GravitySim.PLAYER))
	assert_true(KEY_W in solo and KEY_UP in solo and KEY_SPACE in solo, "WASD, arrows and Space")


func _keys(actions: ControlActions) -> Array[int]:
	var keys: Array[int] = []
	for action in [actions.left, actions.right, actions.up, actions.down, actions.spit]:
		for event in InputMap.action_get_events(action):
			keys.append((event as InputEventKey).physical_keycode)
	return keys


## Whether anything steered the top hole during `ticks` physics ticks of a match nobody touches.
func _top_hole_was_steered(setup: MatchSetup, ticks: int) -> bool:
	var node := MATCH_SCENE.instantiate() as Match
	node.setup = setup
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	var start: Vector2 = node.sim.holes[GravitySim.OPPONENT].target
	var steered := false
	for _i in ticks:
		node._physics_process(1.0 / 60.0)
		steered = steered or node.sim.holes[GravitySim.OPPONENT].target != start
	node.free()
	return steered


func test_no_ai_moves_the_top_hole_in_versus() -> void:
	var vs_ai := MatchSetup.vs_ai(_base(), MatchRules.new(), Settings.ai_profile())
	assert_true(_top_hole_was_steered(vs_ai, 300), "against the AI, the AI steers it")
	assert_false(_top_hole_was_steered(_versus(), 300), "in versus nobody steers the top hole")


func test_the_hud_names_the_players() -> void:
	var node := MATCH_SCENE.instantiate() as Match
	node.setup = _versus()
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	var label := node.find_child("ScoreLabel", true, false) as Label
	assert_eq(label.text, "P1 0 : 0 P2")
	node.free()
	var solo := MATCH_SCENE.instantiate() as Match
	(Engine.get_main_loop() as SceneTree).root.add_child(solo)
	assert_eq((solo.find_child("ScoreLabel", true, false) as Label).text, "YOU 0 : 0 AI")
	solo.free()
