extends TestCase
## A daily match: the anomaly's card before play, the day's stars recorded when it ends, and a
## result panel with Retry and no Next.

const MATCH_SCENE := preload("res://src/game/match/match.tscn")
const DT := 1.0 / 60.0
const DAY := 20803

var _tree: SceneTree
var _progress := ProgressSandbox.new()


func before_each() -> void:
	_tree = Engine.get_main_loop() as SceneTree


## A match on `DAY`; `with_intro` false skips the card, as a restart does.
func _daily_match(with_intro: bool) -> Match:
	_progress.begin()
	var node := MATCH_SCENE.instantiate() as Match
	node.setup = MatchSetup.daily(MatchSetup.DEFAULT_CONFIG, MatchSetup.DAILY, DAY)
	node.setup.intro_seen = not with_intro
	_tree.root.add_child(node)
	return node


func _cleanup(node: Match) -> void:
	_tree.paused = false
	node.free()
	_progress.end()


func _score(node: Match, scorer: int, times: int) -> void:
	for _i in times:
		ForcedGoal.aim(node.sim, scorer)
		node._physics_process(DT)


func _label(node: Node, node_name: String) -> Label:
	return node.find_child(node_name, true, false) as Label


func test_the_anomaly_card_opens_before_play_and_a_restart_skips_it() -> void:
	var node := _daily_match(true)
	var level := node.setup.level
	var card := node.find_child("FactCard", true, false) as FactCard
	assert_true(card.is_open() and _tree.paused, "the card pauses the game")
	assert_eq(_label(card, "CardBody").text, level.intro)
	assert_true(_label(card, "CardTitle").text.contains(level.title))
	(card.find_child("ContinueButton", true, false) as Button).pressed.emit()
	assert_false(_tree.paused, "play starts")
	_cleanup(node)
	var again := _daily_match(false)
	assert_false((again.find_child("FactCard", true, false) as FactCard).is_open(), "no card on restart")
	_cleanup(again)


func test_a_won_daily_match_records_the_days_stars_and_offers_only_retry() -> void:
	var node := _daily_match(false)
	_score(node, GravitySim.PLAYER, node.sim.cfg.points_to_win)
	assert_eq(Progress.daily.stars(DailyDef.day_id(DAY)), 0b111, "won 5-0: every goal met")
	assert_eq(Progress.daily.stars(DailyDef.day_id(DAY + 1)), 0, "other days untouched")
	assert_eq(Progress.model.to_dict().size(), 0, "no campaign level was touched")
	assert_eq((node.find_child("GoalsBox", true, false) as Control).get_child_count(), 3)
	assert_false((node.find_child("NextButton", true, false) as Button).visible)
	assert_eq((node.find_child("RestartButton", true, false) as Button).text, "Retry")
	var saved := ConfigFile.new()
	assert_eq(saved.load(Progress.path), OK, "written to disk")
	assert_eq(saved.get_value(Progress.DAILY_SECTION, str(DAY)), 0b111)
	_cleanup(node)


func test_a_lost_daily_match_records_nothing() -> void:
	var node := _daily_match(false)
	_score(node, GravitySim.OPPONENT, node.sim.cfg.points_to_win)
	assert_eq(Progress.daily.stars(DailyDef.day_id(DAY)), 0)
	assert_false(FileAccess.file_exists(Progress.path), "nothing to save")
	_cleanup(node)


func test_a_worse_retry_keeps_the_best_stars_of_the_day() -> void:
	var node := _daily_match(false)
	_score(node, GravitySim.PLAYER, node.sim.cfg.points_to_win)
	_cleanup(node)
	_progress.begin()
	Progress.daily.record(DailyDef.day_id(DAY), 0b111)
	var retry := MATCH_SCENE.instantiate() as Match
	retry.setup = MatchSetup.daily(MatchSetup.DEFAULT_CONFIG, MatchSetup.DAILY, DAY)
	retry.setup.intro_seen = true
	_tree.root.add_child(retry)
	_score(retry, GravitySim.OPPONENT, 3)
	_score(retry, GravitySim.PLAYER, retry.sim.cfg.points_to_win)
	assert_eq(Progress.daily.stars(DailyDef.day_id(DAY)), 0b111, "a 5-3 win does not take stars away")
	retry.free()
	_progress.end()


## Where the comet and the opponent are after `steps` physics steps of an unplayed daily match.
func _play_unattended(steps: int) -> Array[Vector2]:
	var node := _daily_match(false)
	for _i in steps:
		node._physics_process(DT)
	var out: Array[Vector2] = [node.sim.comet.position, node.sim.holes[GravitySim.OPPONENT].position]
	_cleanup(node)
	return out


func test_two_daily_matches_of_one_day_play_alike_without_input() -> void:
	var first := _play_unattended(900)
	var second := _play_unattended(900)
	assert_eq(first[0], second[0], "same serves")
	assert_eq(first[1], second[1], "same AI play")
