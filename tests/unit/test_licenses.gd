extends TestCase
## Licenses screen: the text carries Godot's license and every bundled component, and every
## component CREDITS.md lists as shipped. Back returns to the Settings screen.

const SCREEN_SCENE := preload("res://src/game/menu/licenses_screen.tscn")
const CREDITS_PATH := "res://CREDITS.md"
const SHIPPED_HEADING := "## Shipped with the game"


## The `###` headings under "Shipped with the game", without the license in parentheses.
func _shipped_components() -> Array[String]:
	var components: Array[String] = []
	var in_section := false
	for line in FileAccess.get_file_as_string(CREDITS_PATH).split("\n"):
		if line.begins_with("## "):
			in_section = line.strip_edges() == SHIPPED_HEADING
		elif in_section and line.begins_with("### "):
			var name := line.trim_prefix("### ")
			var paren := name.find(" (")
			components.append((name if paren < 0 else name.substr(0, paren)).strip_edges())
	return components


func test_text_has_the_godot_license() -> void:
	var text := LicenseText.build()
	var license := Engine.get_license_text().strip_edges()
	assert_true(license != "", "the engine reports its license")
	assert_true(text.contains(license.replace("[", "[lb]")), "Godot's license text is shown")


func test_text_names_every_bundled_component() -> void:
	var text := LicenseText.build()
	var infos := Engine.get_copyright_info()
	assert_true(infos.size() > 0, "the engine lists its components")
	for info in infos:
		var name := str((info as Dictionary).get("name", ""))
		assert_true(text.contains(name.replace("[", "[lb]")), "component %s" % name)


func test_text_has_every_bundled_license() -> void:
	var text := LicenseText.build()
	var licenses := Engine.get_license_info()
	for id in licenses:
		assert_true(text.contains(str(id)), "license %s" % id)


func test_text_credits_every_component_credits_md_ships() -> void:
	var shipped := _shipped_components()
	assert_true(shipped.size() > 0, "CREDITS.md lists shipped components")
	var text := LicenseText.build()
	for component in shipped:
		assert_true(text.contains(component), "CREDITS.md component %s is in the game" % component)


func test_text_renders_as_readable_text() -> void:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.text = LicenseText.build()
	var shown := label.get_parsed_text()
	assert_true(shown.contains("Permission is hereby granted"), "the license reads as plain text")
	assert_false(shown.contains("[b]"), "tags are consumed, not shown")
	label.free()


func test_back_target_is_the_settings_screen() -> void:
	var settings := (load(LicensesScreen.SETTINGS_SCENE) as PackedScene).instantiate()
	assert_true(settings is SettingsScreen, "Back goes to the Settings screen")
	settings.free()


func test_settings_screen_opens_the_licenses_screen() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var settings := (load("res://src/game/settings/settings_screen.tscn") as PackedScene).instantiate()
	tree.root.add_child(settings)
	var button := settings.find_child("LicensesButton") as Button
	assert_true(button != null, "Settings has a Licenses button")
	assert_eq(button.text, "Licenses")
	settings.free()


func test_back_leads_to_the_settings_screen_and_android_back_does_not_quit() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var screen := SCREEN_SCENE.instantiate() as LicensesScreen
	tree.root.add_child(screen)
	assert_false(tree.quit_on_go_back, "the screen handles back itself")
	tree.current_scene = screen
	screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var next := tree.current_scene
	assert_false(screen.is_inside_tree(), "the screen is being replaced")
	tree.current_scene = null
	assert_true(tree.quit_on_go_back, "back is the engine's again once the screen is gone")
	if is_instance_valid(screen):
		screen.free()
	if next != null and is_instance_valid(next):
		next.free()
