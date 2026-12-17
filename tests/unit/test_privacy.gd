extends TestCase
## Privacy screen: says what the game does with data, links the published policy, and Back
## returns to the Settings screen.

const SCREEN_SCENE := preload("res://src/game/menu/privacy_screen.tscn")
const POLICY_PATH := "res://docs/privacy.html"
const PROMISE := "does not collect, send or share any personal data"


func test_screen_and_published_policy_make_the_same_promise() -> void:
	var screen := SCREEN_SCENE.instantiate()
	var text := screen.find_child("Text") as RichTextLabel
	assert_true(text.text.contains(PROMISE), "the screen states the promise")
	assert_true(FileAccess.get_file_as_string(POLICY_PATH).contains(PROMISE), "the policy states it too")
	screen.free()


func test_android_builds_have_no_internet_permission() -> void:
	var presets := ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK)
	var checked := 0
	for section in presets.get_sections():
		if presets.has_section_key(section, "permissions/internet"):
			checked += 1
			assert_false(
				presets.get_value(section, "permissions/internet"), "%s: the policy says no" % section
			)
	assert_true(checked > 0, "the Android presets are checked")


func test_settings_button_opens_the_privacy_screen() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var settings := (load(PrivacyScreen.SETTINGS_SCENE) as PackedScene).instantiate()
	assert_true(settings is SettingsScreen, "Back goes to the Settings screen")
	tree.root.add_child(settings)
	tree.current_scene = settings
	(settings.find_child("PrivacyButton") as Button).pressed.emit()
	assert_false(settings.is_inside_tree(), "Settings is being replaced")
	_drop_current_scene(tree, settings)


func test_android_back_leaves_the_screen_and_does_not_quit() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var screen := SCREEN_SCENE.instantiate() as PrivacyScreen
	tree.root.add_child(screen)
	assert_false(tree.quit_on_go_back, "the screen handles back itself")
	tree.current_scene = screen
	screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(screen.is_inside_tree(), "the screen is being replaced")
	assert_true(tree.quit_on_go_back, "back is the engine's again once the screen is gone")
	_drop_current_scene(tree, screen)


func _drop_current_scene(tree: SceneTree, left: Node) -> void:
	var next := tree.current_scene
	tree.current_scene = null
	if is_instance_valid(left):
		left.free()
	if next != null and is_instance_valid(next):
		next.free()
