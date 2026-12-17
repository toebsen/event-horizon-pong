class_name MatchSettingsScreen
extends Control
## Match settings: points to win, and the "physics lab" with the speed of gravity. Changes are
## saved straight away and apply to the next match.

var _point_buttons: Dictionary[int, Button] = {}

@onready var _points_row: HBoxContainer = %PointsRow
@onready var _lab_toggle: CheckButton = %LabToggle
@onready var _lab_panel: Control = %LabPanel
@onready var _c_slider: HSlider = %CSlider
@onready var _c_label: Label = %CLabel
@onready var _back: Button = %BackButton


func _ready() -> void:
	MenuMusic.play()
	var group := ButtonGroup.new()
	var selected_color := Settings.palette().player_text
	for points: int in Settings.OPTIONS.points_choices:
		var button := Button.new()
		button.text = str(points)
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(88, 72)
		button.add_theme_font_size_override("font_size", 30)
		button.add_theme_color_override("font_pressed_color", selected_color)
		button.add_theme_color_override("font_hover_pressed_color", selected_color)
		button.pressed.connect(_on_points_picked.bind(points))
		_points_row.add_child(button)
		_point_buttons[points] = button
	if _point_buttons.has(Settings.points_to_win):
		_point_buttons[Settings.points_to_win].button_pressed = true

	_c_slider.min_value = Settings.OPTIONS.c_min
	_c_slider.max_value = Settings.OPTIONS.c_max
	_c_slider.step = Settings.OPTIONS.c_step
	_c_slider.value = Settings.c_gravity
	_lab_toggle.button_pressed = Settings.physics_lab
	_lab_toggle.toggled.connect(_on_lab_toggled)
	_c_slider.value_changed.connect(_on_c_changed)
	_back.pressed.connect(_leave)
	# Android back is handled here (see `_notification`), so the engine must not quit on it.
	get_tree().set_quit_on_go_back(false)
	_show_lab()
	_back.grab_focus()


func _exit_tree() -> void:
	get_tree().set_quit_on_go_back(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_leave()


func _show_lab() -> void:
	_lab_panel.visible = Settings.physics_lab
	_c_label.text = "Speed of gravity c = %d" % roundi(Settings.c_gravity)


func _on_points_picked(points: int) -> void:
	Settings.points_to_win = points
	Settings.save_settings()


func _on_lab_toggled(enabled: bool) -> void:
	Settings.physics_lab = enabled
	Settings.save_settings()
	_show_lab()


func _on_c_changed(value: float) -> void:
	Settings.c_gravity = value
	Settings.save_settings()
	_show_lab()


func _leave() -> void:
	MainMenu.open(get_tree(), MainMenu.Page.PLAY)
