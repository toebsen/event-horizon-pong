class_name PauseMenu
extends CanvasLayer
## Pause overlay: freezes the scene tree and offers resume / restart / quit.
## Runs while the tree is paused (process_mode ALWAYS). Opens on the `pause` action,
## the on-screen pause button, Android back, or when the app loses focus. Once the match is
## over, Android back returns to the menu.

signal restart_requested
signal quit_requested

## Set false once the match is over so the result panel can't be covered.
var enabled: bool = true:
	set(value):
		enabled = value
		if not enabled:
			resume()
		elif is_node_ready():
			_pause_button.visible = true

@onready var _pause_button: Button = %PauseButton
@onready var _overlay: Control = %Overlay
@onready var _resume_button: Button = %ResumeButton
@onready var _restart_button: Button = %RestartButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	_overlay.visible = false
	_pause_button.pressed.connect(pause)
	_resume_button.pressed.connect(resume)
	_restart_button.pressed.connect(_leave.bind(restart_requested))
	_quit_button.pressed.connect(_leave.bind(quit_requested))
	# During a match, Android back opens this menu instead of closing the app.
	get_tree().set_quit_on_go_back(false)


func _exit_tree() -> void:
	get_tree().set_quit_on_go_back(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.PAUSE):
		toggle()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			pause()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if enabled:
				toggle()
			else:
				_leave(quit_requested)


func is_open() -> bool:
	return _overlay.visible


func pause() -> void:
	if not enabled or is_open():
		return
	get_tree().paused = true
	_overlay.visible = true
	_pause_button.visible = false
	_resume_button.grab_focus()


func resume() -> void:
	get_tree().paused = false
	_overlay.visible = false
	_pause_button.visible = enabled


func toggle() -> void:
	if is_open():
		resume()
	else:
		pause()


## Unpause before handing control back: a paused tree stays paused across scene changes.
func _leave(request: Signal) -> void:
	resume()
	request.emit()
