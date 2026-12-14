extends TestCase
## A campaign match: intro cards before play, stars recorded when it ends, a result panel with
## the goals and a Next button, and a hint that fits a level without horizons.

const DT := 1.0 / 60.0
const MATCH_SCENE := preload("res://src/game/match/match.tscn")

var _tree: SceneTree
var _progress := ProgressSandbox.new()


func before_each() -> void:
	_tree = Engine.get_main_loop() as SceneTree


func _level(index: int) -> LevelDef:
	return MatchSetup.CAMPAIGN.levels()[index]


## A match on level `index`; `with_intro` false skips the cards, as a restart does.
func _campaign_match(index: int, with_intro: bool) -> Match:
	_progress.begin()
	var node := MATCH_SCENE.instantiate() as Match
	node.setup = MatchSetup.for_level(MatchSetup.DEFAULT_CONFIG, MatchSetup.CAMPAIGN, _level(index))
	node.setup.intro_seen = not with_intro
	_tree.root.add_child(node)
	return node


func _cleanup(node: Match) -> void:
	_tree.paused = false
	node.free()
	_progress.end()


## `scorer` puts the comet across the opponent's (PLAYER scores) or the player's goal line,
## `times` times.
func _score(node: Match, scorer: int, times: int) -> void:
	var from_z := -9.55 if scorer == GravitySim.PLAYER else 9.55
	for _i in times:
		node.sim.comet.state = Comet.State.FREE
		node.sim.comet.position = Vector2(0.0, from_z)
		node.sim.comet.velocity = Vector2(0.0, 12.0 * signf(from_z))
		node._physics_process(DT)


func _label(node: Node, node_name: String) -> Label:
	return node.find_child(node_name, true, false) as Label


func _press(node: Node, button_name: String) -> void:
	(node.find_child(button_name, true, false) as Button).pressed.emit()


func test_the_first_level_of_a_chapter_shows_the_chapter_card_then_the_level_card() -> void:
	var node := _campaign_match(0, true)
	var card := node.find_child("FactCard", true, false) as FactCard
	assert_true(card.is_open(), "a card opens before play")
	assert_true(_tree.paused, "the game waits behind it")
	var chapter := MatchSetup.CAMPAIGN.chapters[0]
	assert_eq(_label(card, "CardTitle").text, chapter.title)
	assert_eq(_label(card, "CardBody").text, chapter.intro)
	_press(card, "ContinueButton")
	assert_true(card.is_open(), "then the level's card")
	assert_eq(_label(card, "CardTitle").text, "1.1 %s" % _level(0).title)
	assert_eq(_label(card, "CardBody").text, _level(0).intro)
	assert_eq((card.find_child("ContinueButton", true, false) as Button).text, "Play")
	assert_true(_tree.paused)
	_press(card, "ContinueButton")
	assert_false(card.is_open())
	assert_false(_tree.paused, "play starts")
	_cleanup(node)


func test_a_later_level_shows_only_its_own_card() -> void:
	var node := _campaign_match(1, true)
	var card := node.find_child("FactCard", true, false) as FactCard
	assert_eq(_label(card, "CardTitle").text, "1.2 %s" % _level(1).title)
	_press(card, "ContinueButton")
	assert_false(card.is_open(), "no chapter card in the middle of a chapter")
	assert_false(_tree.paused)
	_cleanup(node)


func test_a_restart_skips_the_cards() -> void:
	var node := _campaign_match(0, false)
	var card := node.find_child("FactCard", true, false) as FactCard
	assert_false(card.is_open())
	assert_false(_tree.paused)
	_cleanup(node)


func test_the_pause_button_is_back_once_the_cards_are_closed() -> void:
	var node := _campaign_match(0, true)
	var card := node.find_child("FactCard", true, false) as FactCard
	_press(card, "ContinueButton")
	_press(card, "ContinueButton")
	assert_true((node.find_child("PauseButton", true, false) as Button).visible)
	_cleanup(node)


func test_a_won_match_records_its_stars_and_offers_the_next_level() -> void:
	var node := _campaign_match(0, false)
	_score(node, GravitySim.PLAYER, node.sim.cfg.points_to_win)
	assert_eq(Progress.model.stars(_level(0).id), 0b111, "won 5-0: every goal met")
	assert_true((node.find_child("GameOver", true, false) as Control).visible)
	assert_eq(_label(node, "ResultLabel").text, "YOU WIN!")
	assert_eq((node.find_child("GoalsBox", true, false) as Control).get_child_count(), 3)
	assert_true((node.find_child("NextButton", true, false) as Button).visible, "level 2 is open")
	assert_eq((node.find_child("RestartButton", true, false) as Button).text, "Retry")
	var saved := ConfigFile.new()
	assert_eq(saved.load(Progress.path), OK, "written to disk")
	assert_eq(saved.get_value(Progress.SECTION, String(_level(0).id)), 0b111)
	_cleanup(node)


func test_the_result_panel_marks_only_the_goals_met_this_match() -> void:
	var node := _campaign_match(0, false)
	_score(node, GravitySim.OPPONENT, 3)
	_score(node, GravitySim.PLAYER, node.sim.cfg.points_to_win)
	var marks: Array[int] = []
	for line: Control in (node.find_child("GoalsBox", true, false) as Control).get_children():
		marks.append((line.find_child("Stars", true, false) as StarRow).lit_count())
	assert_eq(marks, [1, 1, 0] as Array[int], "won 5-3: win and win by 2, not by 3")
	assert_eq(Progress.model.stars(_level(0).id), 0b011)
	_cleanup(node)


func test_a_lost_match_records_nothing_and_has_no_next_on_an_unwon_level() -> void:
	var node := _campaign_match(0, false)
	_score(node, GravitySim.OPPONENT, node.sim.cfg.points_to_win)
	assert_eq(_label(node, "ResultLabel").text, "AI WINS")
	assert_eq(Progress.model.stars(_level(0).id), 0)
	assert_false((node.find_child("NextButton", true, false) as Button).visible)
	assert_false(FileAccess.file_exists(Progress.path), "nothing to save")
	_cleanup(node)


func test_the_last_level_has_no_next() -> void:
	var levels := MatchSetup.CAMPAIGN.levels()
	var node := _campaign_match(levels.size() - 1, false)
	Progress.model.record(levels[levels.size() - 2].id, 1)
	_score(node, GravitySim.PLAYER, node.sim.cfg.points_to_win)
	assert_false((node.find_child("NextButton", true, false) as Button).visible)
	_cleanup(node)


func test_the_hint_of_a_level_without_horizons_does_not_mention_capture_or_spit() -> void:
	var node := _campaign_match(0, false)
	assert_false(node.sim.cfg.horizons, "chapter 1 has no horizons")
	var hint := _label(node, "HintLabel").text.to_lower()
	assert_false(hint.contains("spit") or hint.contains("captur"), hint)
	_cleanup(node)


func test_the_hint_of_a_normal_match_still_explains_spit() -> void:
	_progress.begin()
	var node := MATCH_SCENE.instantiate() as Match
	_tree.root.add_child(node)
	assert_true(_label(node, "HintLabel").text.contains("SPIT"))
	node.free()
	_progress.end()
