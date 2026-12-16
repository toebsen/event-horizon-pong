class_name MainMenu
extends Control
## Title screen with three pages: root (Play, Campaign, Tutorial, Settings), Play (vs AI, local versus,
## daily anomaly, match settings) and vs AI (difficulty). Only one page is visible at a time.

enum Page { ROOT, PLAY, VS_AI }

const SETTINGS_SCENE := "res://src/game/settings/settings_screen.tscn"
const MATCH_SETTINGS_SCENE := "res://src/game/menu/match_settings.tscn"
## Loaded by path when needed: a `preload` of this scene from its own script would be cyclic.
const MENU_SCENE := "res://src/game/menu/main_menu.tscn"
## Size of the stars on the daily anomaly button.
const DAILY_STAR_SIZE := 22.0
const PARENT := {Page.PLAY: Page.ROOT, Page.VS_AI: Page.PLAY}

## The page shown first. Set before the menu enters the tree (see `open`).
var start_page: Page = Page.ROOT

var _pages: Dictionary[Page, Control] = {}
var _page: Page = Page.ROOT
## The UTC day the daily button shows, so the button and the match it starts agree across midnight.
var _day: int = 0

@onready var _first_buttons: Dictionary[Page, Button] = {
	Page.ROOT: %PlayButton, Page.PLAY: %VsAiButton, Page.VS_AI: %NormalButton
}


## Replaces the running scene with the menu, opened on `page`.
static func open(tree: SceneTree, page: Page) -> void:
	var scene := load(MENU_SCENE) as PackedScene
	var node := scene.instantiate() as MainMenu
	node.start_page = page
	tree.change_scene_to_node(node)


func _ready() -> void:
	MenuMusic.play()
	_pages = {Page.ROOT: %RootPage, Page.PLAY: %PlayPage, Page.VS_AI: %VsAiPage}
	(%PlayButton as Button).pressed.connect(_show.bind(Page.PLAY))
	(%CampaignButton as Button).pressed.connect(CampaignScreen.open.bind(get_tree()))
	(%DailyButton as Button).pressed.connect(_start_daily)
	(%TutorialButton as Button).pressed.connect(_start_tutorial)
	(%SettingsButton as Button).pressed.connect(get_tree().change_scene_to_file.bind(SETTINGS_SCENE))
	(%VsAiButton as Button).pressed.connect(_show.bind(Page.VS_AI))
	(%VersusButton as Button).pressed.connect(_start_versus)
	(%MatchSettingsButton as Button).pressed.connect(
		get_tree().change_scene_to_file.bind(MATCH_SETTINGS_SCENE)
	)
	(%PlayBackButton as Button).pressed.connect(_go_back)
	(%EasyButton as Button).pressed.connect(_start.bind("easy"))
	(%NormalButton as Button).pressed.connect(_start.bind("normal"))
	(%HardButton as Button).pressed.connect(_start.bind("hard"))
	(%VsAiBackButton as Button).pressed.connect(_go_back)
	_show_daily()
	_show(start_page)
	# Only a real start: the smoke boot, screenshots and tests add the menu by hand (it is not the
	# current scene), and must neither launch the tutorial nor mark it seen.
	if start_page == Page.ROOT and get_tree().current_scene == self and Settings.take_first_run():
		_launch_tutorial.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _page != Page.ROOT:
		_go_back()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _page != Page.ROOT:
		_go_back()


func _exit_tree() -> void:
	get_tree().set_quit_on_go_back(true)


func _show(page: Page) -> void:
	_page = page
	# Android back climbs a page, so only the root page lets the engine quit on it.
	get_tree().set_quit_on_go_back(page == Page.ROOT)
	for key: Page in _pages:
		_pages[key].visible = key == page
	_first_buttons[page].grab_focus()


func _go_back() -> void:
	var parent: Page = PARENT[_page]
	_show(parent)


func _start(difficulty: String) -> void:
	Settings.difficulty = difficulty
	Settings.save_settings()
	Match.launch(get_tree(), MatchSetup.from_settings())


## Today's title and the stars earned on it so far, on the Daily anomaly button.
func _show_daily() -> void:
	_day = MatchSetup.today()
	var button := %DailyButton as Button
	button.text = "Daily anomaly\n%s" % MatchSetup.DAILY.for_day(_day).title
	var stars := StarRow.new()
	stars.star_size = DAILY_STAR_SIZE
	stars.configure(3, Progress.daily.stars(DailyDef.day_id(_day)))
	stars.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	button.add_child(stars)


func _start_daily() -> void:
	Match.launch(get_tree(), MatchSetup.daily(MatchSetup.DEFAULT_CONFIG, MatchSetup.DAILY, _day))


func _start_versus() -> void:
	Match.launch(get_tree(), MatchSetup.versus(MatchSetup.DEFAULT_CONFIG, Settings.match_rules()))


func _start_tutorial() -> void:
	Settings.mark_tutorial_seen()
	_launch_tutorial()


func _launch_tutorial() -> void:
	Match.launch(get_tree(), MatchSetup.for_tutorial(MatchSetup.DEFAULT_CONFIG, MatchSetup.TUTORIAL_DEF))
