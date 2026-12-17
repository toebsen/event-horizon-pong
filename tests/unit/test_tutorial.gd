extends TestCase
## Tutorial: each lesson is recognised from what really happens in the simulation, and the
## tutorial runs inside the match with a fact card after every lesson.

const DT := 1.0 / 60.0
const BACK_LINE := Vector2(0.5, 8.6)
const MATCH_SCENE := preload("res://src/game/match/match.tscn")

var _tree: SceneTree


func before_each() -> void:
	_tree = Engine.get_main_loop() as SceneTree


func _def() -> TutorialDef:
	return load("res://config/tutorial/tutorial.tres") as TutorialDef


func _sim() -> GravitySim:
	var cfg := make_config()
	cfg.auto_serve = false
	return GravitySim.new(cfg, DT)


## A tracker attached to `sim` and moved on to the step of `kind` by completing the earlier ones.
func _tracker_at(sim: GravitySim, kind: TutorialStep.Kind) -> TutorialTracker:
	var tracker := TutorialTracker.new(_def())
	tracker.attach(sim)
	for _i in 5:
		if tracker.current().kind == kind:
			return tracker
		_complete_current(sim, tracker)
	failures.append("could not reach the step")
	return tracker


func _complete_current(sim: GravitySim, tracker: TutorialTracker) -> void:
	match tracker.current().kind:
		TutorialStep.Kind.STEER:
			var hole: BlackHole = sim.holes[GravitySim.PLAYER]
			hole.target = hole.position + Vector2(-3.5, -1.0)
			for _i in 600:
				if tracker.update(sim):
					break
				sim.step(DT)
			for _i in 120:
				sim.step(DT)  # let the hole settle so its gravity has no lag left
			return
		TutorialStep.Kind.SLING:
			_fly_past_the_hole(sim)
			for _i in 90:
				if tracker.update(sim):
					return
				sim.step(DT)
			return
		TutorialStep.Kind.SPIT:
			sim.spat.emit(GravitySim.PLAYER)
	tracker.update(sim)


## Comet passing the player's hole at 1.5 units, fast enough not to be swallowed.
func _fly_past_the_hole(sim: GravitySim) -> void:
	var hole: BlackHole = sim.holes[GravitySim.PLAYER]
	sim.comet.state = Comet.State.FREE
	sim.comet.position = hole.position + Vector2(1.5, -4.0)
	sim.comet.velocity = Vector2(0.0, 6.0)


func test_the_tutorial_teaches_steer_sling_spit_then_explains_mass() -> void:
	var kinds: Array[TutorialStep.Kind] = []
	for step in _def().steps:
		kinds.append(step.kind)
		assert_true(step.card_title != "" and step.card_body != "", "has a card")
		var has_task := step.kind != TutorialStep.Kind.MASS
		assert_eq(step.instruction != "", has_task, "an instruction exactly when there is something to do")
	var expected: Array[TutorialStep.Kind] = [
		TutorialStep.Kind.STEER, TutorialStep.Kind.SLING, TutorialStep.Kind.SPIT, TutorialStep.Kind.MASS
	]
	assert_eq(kinds, expected)


func test_steering_completes_once_the_hole_has_moved_far_enough() -> void:
	var sim := _sim()
	var tracker := TutorialTracker.new(_def())
	var hole: BlackHole = sim.holes[GravitySim.PLAYER]
	assert_false(tracker.update(sim), "nothing moved yet")
	hole.target = hole.position + Vector2(8.0, -2.0)
	var needed := tracker.current().steer_distance
	var start := hole.position
	var done_after := -1
	for i in 120:
		sim.step(DT)
		if tracker.update(sim):
			done_after = i
			break
	assert_gt(done_after, 0, "completes while the hole travels")
	assert_gt(hole.position.distance_to(start), needed - 0.01, "only after the required distance")
	assert_eq(tracker.step_index, 1, "moves on to the slingshot")


func test_steering_back_and_forth_counts_and_says_so() -> void:
	var sim := _sim()
	var tracker := TutorialTracker.new(_def())
	var hole: BlackHole = sim.holes[GravitySim.PLAYER]
	var start := hole.position
	tracker.update(sim)
	assert_eq(tracker.instruction(sim), _def().steps[0].instruction, "nothing moved yet")
	var farthest := 0.0
	var read_while_moving := ""
	for i in 600:
		hole.target = start + Vector2(1.0 if i % 60 < 30 else -1.0, 0.0)
		sim.step(DT)
		farthest = maxf(farthest, hole.position.distance_to(start))
		if tracker.update(sim):
			break
		read_while_moving = tracker.instruction(sim)
	assert_eq(read_while_moving, _def().steps[0].moving_instruction, "the first movement is confirmed")
	assert_eq(tracker.step_index, 1, "dragging around is steering")
	assert_gt(_def().steps[0].steer_distance, farthest, "it never got that far from its start")


func test_a_flyby_that_bends_the_comet_completes_the_slingshot() -> void:
	var sim := _sim()
	var tracker := _tracker_at(sim, TutorialStep.Kind.SLING)
	_fly_past_the_hole(sim)
	var completed := false
	for _i in 120:
		sim.step(DT)
		if tracker.update(sim):
			completed = true
			break
	assert_true(completed, "the hole bent the comet's path")


func test_a_comet_that_stays_far_away_is_not_a_slingshot() -> void:
	var sim := _sim()
	var tracker := _tracker_at(sim, TutorialStep.Kind.SLING)
	sim.comet.state = Comet.State.FREE
	sim.comet.position = Vector2(0.0, -5.0)
	sim.comet.velocity = Vector2(0.0, -6.0)
	for _i in 30:
		sim.step(DT)
		assert_false(tracker.update(sim))


func test_a_swallowed_comet_is_not_a_slingshot() -> void:
	var sim := _sim()
	var tracker := _tracker_at(sim, TutorialStep.Kind.SLING)
	var hole: BlackHole = sim.holes[GravitySim.PLAYER]
	sim.comet.state = Comet.State.FREE
	sim.comet.position = hole.position + Vector2(0.0, -2.5)
	sim.comet.velocity = Vector2(0.0, 6.0)
	for _i in 60:
		sim.step(DT)
		assert_false(tracker.update(sim), "falling straight in is a swallow, not a sling")
	assert_eq(sim.comet.state, Comet.State.HELD, "the hole did swallow it")
	assert_eq(tracker.step_index, 1)


func test_the_players_spit_completes_the_last_lesson_and_the_ais_does_not() -> void:
	var sim := _sim()
	var tracker := _tracker_at(sim, TutorialStep.Kind.SPIT)
	sim.spat.emit(GravitySim.OPPONENT)
	assert_false(tracker.update(sim), "the AI's spit doesn't count")
	sim.spat.emit(GravitySim.PLAYER)
	assert_true(tracker.update(sim))
	assert_eq(tracker.current().kind, TutorialStep.Kind.MASS, "on to the mass card")


func test_the_mass_card_follows_at_once_and_ends_the_tutorial() -> void:
	var sim := _sim()
	var tracker := _tracker_at(sim, TutorialStep.Kind.MASS)
	assert_true(tracker.update(sim), "nothing to do: its card opens on the next tick")
	assert_true(tracker.is_done())
	assert_false(tracker.update(sim), "nothing more to report")


func test_an_early_spit_is_not_credited_to_the_last_lesson() -> void:
	var sim := _sim()
	var tracker := TutorialTracker.new(_def())
	tracker.attach(sim)
	sim.spat.emit(GravitySim.PLAYER)
	tracker.update(sim)
	assert_eq(tracker.step_index, 0, "a spit while steering finishes nothing")
	var at_spit := _tracker_at(sim, TutorialStep.Kind.SPIT)
	assert_false(at_spit.update(sim), "and isn't remembered for later")


func _tutorial_match() -> Match:
	var node := MATCH_SCENE.instantiate() as Match
	node.setup = MatchSetup.for_tutorial(load("res://config/default_sim_config.tres") as SimConfig, _def())
	_tree.root.add_child(node)
	return node


func _cleanup(node: Match) -> void:
	_tree.paused = false
	node.free()


func test_the_tutorial_match_has_one_human_a_parked_opponent_and_a_waiting_comet() -> void:
	var node := _tutorial_match()
	assert_eq(node.setup.human_holes(), PackedInt32Array([GravitySim.PLAYER]))
	assert_false(node.sim.cfg.auto_serve)
	var start: Vector2 = node.sim.holes[GravitySim.OPPONENT].target
	for _i in 150:
		node._physics_process(DT)
	assert_eq(node.sim.holes[GravitySim.OPPONENT].target, start, "nobody steers the opponent")
	assert_eq(node.sim.comet.state, Comet.State.RESPAWNING, "no comet in the steering lesson")
	_cleanup(node)


func _label(node: Match, label_name: String) -> Label:
	return node.find_child(label_name, true, false) as Label


## Steers through the first lesson and closes its card.
func _finish_steering(node: Match) -> void:
	var director := node.find_child("TutorialDirector", true, false) as TutorialDirector
	var hole: BlackHole = node.sim.holes[GravitySim.PLAYER]
	hole.target = hole.position + Vector2(8.0, -2.0)
	for _i in 240:
		node._physics_process(DT)
		if director.is_card_open():
			break
	(director.find_child("ContinueButton", true, false) as Button).pressed.emit()


func test_the_slingshot_serve_leaves_time_to_read_and_does_not_fly_into_the_hole() -> void:
	for spot: Vector2 in [
		Vector2(0.0, 3.0), Vector2(5.0, 3.0), Vector2(-5.0, 8.0), Vector2(0.5, 6.5), BACK_LINE
	]:
		var node := _tutorial_match()
		_finish_steering(node)
		var hole: BlackHole = node.sim.holes[GravitySim.PLAYER]
		hole.target = spot
		var served_at: Array[float] = []
		node.sim.served.connect(func() -> void: served_at.append(node.sim.time))
		var began := node.sim.time
		var director := node.find_child("TutorialDirector", true, false) as TutorialDirector
		for _i in 300:
			node._physics_process(DT)
			if director.is_card_open() or node.sim.comet.state == Comet.State.HELD:
				break
		assert_gt(served_at[0] - began, 1.4, "time to read the instruction")
		assert_eq(node.sim.captures[GravitySim.PLAYER], 0, "%s: a resting hole doesn't catch it" % spot)
		# At the back line the comet leaves the field before it has turned: the player must come forward.
		if spot != BACK_LINE:
			assert_true(director.is_card_open(), "%s: passing beside the hole bends it" % spot)
		_cleanup(node)


func test_a_comet_that_got_past_changes_the_advice() -> void:
	var node := _tutorial_match()
	_finish_steering(node)
	ForcedGoal.aim(node.sim, GravitySim.OPPONENT)
	node._physics_process(DT)
	node._physics_process(DT)
	assert_eq(_label(node, "InstructionLabel").text, _def().steps[1].missed_instruction)
	_cleanup(node)


func test_catching_the_comet_in_the_slingshot_lesson_says_what_went_wrong() -> void:
	var node := _tutorial_match()
	_finish_steering(node)
	var sling := _def().steps[1]
	node.sim.comet.state = Comet.State.FREE
	node.sim.comet.position = node.sim.holes[GravitySim.PLAYER].position
	node._physics_process(DT)
	node._physics_process(DT)
	assert_eq(node.sim.comet.state, Comet.State.HELD, "the player caught it")
	assert_eq(_label(node, "InstructionLabel").text, sling.held_instruction)
	node.sim.spit(GravitySim.PLAYER, 0.0)
	node._physics_process(DT)
	assert_eq(_label(node, "InstructionLabel").text, sling.instruction, "free again: back to the task")
	_cleanup(node)


func test_a_comet_held_by_the_opponent_keeps_the_instruction() -> void:
	var node := _tutorial_match()
	_finish_steering(node)
	node.sim.comet.state = Comet.State.FREE
	node.sim.comet.position = node.sim.holes[GravitySim.OPPONENT].position
	node._physics_process(DT)
	node._physics_process(DT)
	assert_eq(node.sim.comet.held_by, GravitySim.OPPONENT)
	assert_eq(_label(node, "InstructionLabel").text, _def().steps[1].instruction)
	_cleanup(node)


func test_a_tutorial_goal_is_announced_and_no_number_looks_like_a_score() -> void:
	var node := _tutorial_match()
	for label_name: String in ["ScoreLabel", "TargetLabel", "MassLabel"]:
		assert_false(_label(node, label_name).visible, label_name)
	ForcedGoal.aim(node.sim, GravitySim.PLAYER)
	node._physics_process(DT)
	assert_true(_label(node, "ToastLabel").text.begins_with("GOAL!"), "the player's goal")
	ForcedGoal.aim(node.sim, GravitySim.OPPONENT)
	node._physics_process(DT)
	assert_true(_label(node, "ToastLabel").text.begins_with("AI scores"), "a goal against")
	_cleanup(node)


func test_a_finished_lesson_pauses_for_a_fact_card_and_continue_starts_the_next() -> void:
	var node := _tutorial_match()
	var director := node.find_child("TutorialDirector", true, false) as TutorialDirector
	var hole: BlackHole = node.sim.holes[GravitySim.PLAYER]
	hole.target = hole.position + Vector2(8.0, -2.0)
	for _i in 240:
		node._physics_process(DT)
		if director.is_card_open():
			break
	assert_true(director.is_card_open(), "the steering lesson ended with a card")
	assert_true(_tree.paused, "the game stops behind the card")
	var title := director.find_child("CardTitle", true, false) as Label
	assert_eq(title.text, _def().steps[0].card_title)
	(director.find_child("ContinueButton", true, false) as Button).pressed.emit()
	assert_false(_tree.paused, "continue resumes")
	assert_false(director.is_card_open())
	var instruction := node.find_child("InstructionLabel", true, false) as Label
	assert_eq(instruction.text, _def().steps[1].instruction, "next lesson's instruction")
	var served_vy: Array[float] = []
	node.sim.served.connect(func() -> void: served_vy.append(node.sim.comet.velocity.y))
	for _i in 120:
		node._physics_process(DT)
	assert_eq(served_vy.size(), 1, "the comet is served for the slingshot")
	assert_gt(served_vy[0], 0.0, "toward the player")
	_cleanup(node)
