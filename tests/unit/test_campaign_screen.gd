extends TestCase
## Campaign screen: lists every level, locks the ones the player has not reached and shows the
## stars earned so far.

const SCREEN_SCENE := preload("res://src/game/menu/campaign_screen.tscn")

var _screen: CampaignScreen
var _progress := ProgressSandbox.new()


func _open() -> void:
	_progress.begin()
	_screen = SCREEN_SCENE.instantiate() as CampaignScreen
	(Engine.get_main_loop() as SceneTree).root.add_child(_screen)


## The screen is built when it opens, so progress is recorded before `_reopen`.
func _reopen() -> void:
	_screen.free()
	_screen = SCREEN_SCENE.instantiate() as CampaignScreen
	(Engine.get_main_loop() as SceneTree).root.add_child(_screen)


func _button(level: LevelDef) -> Button:
	return _screen.find_child(String(level.id), true, false) as Button


func _stars(level: LevelDef) -> StarRow:
	return _button(level).find_child("Stars", true, false) as StarRow


func _cleanup() -> void:
	_screen.free()
	_progress.end()


func test_every_level_has_a_button_and_every_chapter_a_title() -> void:
	_open()
	for level in MatchSetup.CAMPAIGN.levels():
		assert_true(_button(level) != null, "button for %s" % level.id)
	var titles: Array[String] = []
	for node in (_screen.find_child("Levels", true, false) as Control).get_children():
		if node is Label:
			titles.append((node as Label).text)
	var expected: Array[String] = []
	for chapter in MatchSetup.CAMPAIGN.chapters:
		expected.append(chapter.title.to_upper())
	assert_eq(titles, expected)
	_cleanup()


func test_only_the_first_level_is_open_on_empty_progress() -> void:
	_open()
	var levels := MatchSetup.CAMPAIGN.levels()
	assert_false(_button(levels[0]).disabled, "first level is open")
	for i in range(1, levels.size()):
		assert_true(_button(levels[i]).disabled, "%s is locked" % levels[i].id)
	_cleanup()


func test_a_star_on_level_one_opens_level_two_and_no_more() -> void:
	_open()
	var levels := MatchSetup.CAMPAIGN.levels()
	Progress.model.record(levels[0].id, 0b001)
	_reopen()
	assert_false(_button(levels[1]).disabled, "level 2 is open")
	assert_true(_button(levels[2]).disabled, "level 3 is still locked")
	_cleanup()


func test_a_level_shows_its_number_title_and_stars() -> void:
	_open()
	var level := MatchSetup.CAMPAIGN.levels()[1]
	assert_eq(_button(level).text, "1.2  %s" % level.title)
	assert_eq(_stars(level).lit_count(), 0)
	Progress.model.record(level.id, 0b101)
	_reopen()
	assert_eq(_stars(level).lit_count(), 2, "the first and third goal")
	assert_true(StarRow.is_lit(0b101, 2) and not StarRow.is_lit(0b101, 1))
	_cleanup()


func test_android_back_returns_to_the_menu_and_does_not_quit_the_app() -> void:
	_open()
	var tree := Engine.get_main_loop() as SceneTree
	assert_false(tree.quit_on_go_back, "the screen handles back itself")
	# The menu that replaces the screen starts the tutorial on a first run: it has been seen.
	Settings.tutorial_seen = true
	tree.current_scene = _screen
	_screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(_screen.is_inside_tree(), "the screen is being replaced by the menu")
	tree.current_scene = null
	assert_true(tree.quit_on_go_back, "back is the engine's again once the screen is gone")
	_cleanup()
