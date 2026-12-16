extends TestCase
## Main menu: each start page shows exactly that page, and Back climbs Play -> Root.

const MENU_SCENE := preload("res://src/game/menu/main_menu.tscn")
const PAGE_NODES := ["RootPage", "PlayPage", "VsAiPage"]

var _seen_before: bool
var _menu: MainMenu


func before_each() -> void:
	_seen_before = Settings.tutorial_seen
	Settings.tutorial_seen = true


func _open(page: MainMenu.Page) -> void:
	_menu = MENU_SCENE.instantiate() as MainMenu
	_menu.start_page = page
	(Engine.get_main_loop() as SceneTree).root.add_child(_menu)


func _visible_pages() -> Array[String]:
	var shown: Array[String] = []
	for page_name: String in PAGE_NODES:
		if (_menu.find_child(page_name) as Control).visible:
			shown.append(page_name)
	return shown


func _press(button_name: String) -> void:
	(_menu.find_child(button_name) as Button).pressed.emit()


func _cleanup() -> void:
	_menu.free()
	Settings.tutorial_seen = _seen_before


func test_each_start_page_shows_only_itself() -> void:
	var expected: Array[String] = ["RootPage", "PlayPage", "VsAiPage"]
	for page: MainMenu.Page in [MainMenu.Page.ROOT, MainMenu.Page.PLAY, MainMenu.Page.VS_AI]:
		_open(page)
		assert_eq(_visible_pages(), [expected[page]] as Array[String], "start page %d" % page)
		if page != MainMenu.Page.VS_AI:
			_menu.free()
	_cleanup()


func test_back_from_vs_ai_reaches_play_then_root() -> void:
	_open(MainMenu.Page.ROOT)
	_press("PlayButton")
	assert_eq(_visible_pages(), ["PlayPage"] as Array[String], "Play opens the play page")
	_press("VsAiButton")
	assert_eq(_visible_pages(), ["VsAiPage"] as Array[String], "vs AI opens difficulties")
	_press("VsAiBackButton")
	assert_eq(_visible_pages(), ["PlayPage"] as Array[String], "back to play")
	_press("PlayBackButton")
	assert_eq(_visible_pages(), ["RootPage"] as Array[String], "back to root")
	_cleanup()


func test_the_root_page_lists_play_campaign_tutorial_settings_in_order() -> void:
	_open(MainMenu.Page.ROOT)
	var expected: Array[String] = ["PlayButton", "CampaignButton", "TutorialButton", "SettingsButton"]
	assert_eq(_child_names("RootPage"), expected)
	_cleanup()


func test_the_play_page_lists_the_daily_anomaly_after_local_versus() -> void:
	_open(MainMenu.Page.PLAY)
	var expected: Array[String] = [
		"VsAiButton", "VersusButton", "DailyButton", "MatchSettingsButton", "PlayBackButton"
	]
	assert_eq(_child_names("PlayPage"), expected)
	_cleanup()


func test_the_campaign_button_leaves_the_menu_for_the_campaign_screen() -> void:
	_open(MainMenu.Page.ROOT)
	var tree := Engine.get_main_loop() as SceneTree
	tree.current_scene = _menu
	_press("CampaignButton")
	assert_false(_menu.is_inside_tree(), "the menu is being replaced")
	tree.current_scene = null
	_cleanup()


func test_the_daily_button_shows_todays_anomaly_and_its_stars() -> void:
	var day := MatchSetup.today()
	var had := Progress.daily
	Progress.daily = StarRecord.new()
	Progress.daily.record(DailyDef.day_id(day), 0b011)
	_open(MainMenu.Page.PLAY)
	var button := _menu.find_child("DailyButton") as Button
	assert_true(button.text.contains(MatchSetup.DAILY.for_day(day).title), button.text)
	var stars := button.get_child(0) as StarRow
	assert_eq(stars.lit_count(), 2, "two of the three goals met")
	_cleanup()
	Progress.daily = had


func test_android_back_quits_only_from_the_root_page() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_open(MainMenu.Page.ROOT)
	assert_true(tree.quit_on_go_back, "back on the root page closes the app")
	_press("PlayButton")
	assert_false(tree.quit_on_go_back, "back on the play page climbs to the root instead")
	_menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_eq(_visible_pages(), ["RootPage"] as Array[String])
	assert_true(tree.quit_on_go_back)
	_cleanup()
	assert_true(tree.quit_on_go_back, "leaving the menu restores the default")


func _child_names(page: String) -> Array[String]:
	var names: Array[String] = []
	for node in (_menu.find_child(page) as Control).get_children():
		names.append(node.name)
	return names
