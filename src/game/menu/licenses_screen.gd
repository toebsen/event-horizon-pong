class_name LicensesScreen
extends Control
## The legal notices: this game's credits, Godot's license and every bundled component
## (`LicenseText`). Back returns to the Settings screen.

const SCREEN_SCENE := "res://src/game/menu/licenses_screen.tscn"
const SETTINGS_SCENE := "res://src/game/settings/settings_screen.tscn"

@onready var _text: RichTextLabel = %Text
@onready var _back: Button = %BackButton


## Replaces the running scene with the licenses screen.
static func open(tree: SceneTree) -> void:
	tree.change_scene_to_file(SCREEN_SCENE)


func _ready() -> void:
	_text.text = LicenseText.build()
	_back.pressed.connect(_leave)
	# Android back is handled here (see `_notification`), so the engine must not quit on it.
	get_tree().set_quit_on_go_back(false)
	_back.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_leave()
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	get_tree().set_quit_on_go_back(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_leave()


func _leave() -> void:
	get_tree().change_scene_to_file(SETTINGS_SCENE)
