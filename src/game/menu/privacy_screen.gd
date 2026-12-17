class_name PrivacyScreen
extends Control
## The privacy policy in short, readable offline, and a button that opens the full policy
## (`docs/privacy.html`, published by `just pages`) in the browser. Back returns to Settings.

const SCREEN_SCENE := "res://src/game/menu/privacy_screen.tscn"
const SETTINGS_SCENE := "res://src/game/settings/settings_screen.tscn"
const POLICY_URL := "https://www.tobiasbichlmaier.de/event-horizon-pong/privacy.html"

@onready var _policy: Button = %PolicyButton
@onready var _back: Button = %BackButton


## Replaces the running scene with the privacy screen.
static func open(tree: SceneTree) -> void:
	tree.change_scene_to_file(SCREEN_SCENE)


func _ready() -> void:
	_policy.pressed.connect(_open_policy)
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


func _open_policy() -> void:
	OS.shell_open(POLICY_URL)


func _leave() -> void:
	get_tree().change_scene_to_file(SETTINGS_SCENE)
