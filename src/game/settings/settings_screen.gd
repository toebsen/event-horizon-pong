class_name SettingsScreen
extends Control
## Player settings: sound volume, haptics, the colour-blind safe palette and the left-handed touch
## offset, plus buttons to the Licenses and Privacy screens. Changes apply and save straight away.

const MENU_SCENE := "res://src/game/menu/main_menu.tscn"

@onready var _volume: HSlider = %VolumeSlider
@onready var _volume_label: Label = %VolumeLabel
@onready var _haptics: CheckButton = %HapticsToggle
@onready var _colour_safe: CheckButton = %ColourSafeToggle
@onready var _screen_shake: CheckButton = %ScreenShakeToggle
@onready var _left_handed: CheckButton = %LeftHandedToggle
@onready var _licenses: Button = %LicensesButton
@onready var _privacy: Button = %PrivacyButton
@onready var _back: Button = %BackButton


func _ready() -> void:
	MenuMusic.play()
	_volume.value = Settings.master_volume
	_haptics.button_pressed = Settings.haptics_enabled
	_colour_safe.button_pressed = Settings.colour_safe
	_screen_shake.button_pressed = Settings.screen_shake
	_left_handed.button_pressed = Settings.left_handed
	_show_volume()
	_volume.value_changed.connect(_on_volume_changed)
	_haptics.toggled.connect(_on_haptics_toggled)
	_colour_safe.toggled.connect(_on_colour_safe_toggled)
	_screen_shake.toggled.connect(_on_screen_shake_toggled)
	_left_handed.toggled.connect(_on_left_handed_toggled)
	_licenses.pressed.connect(_open_licenses)
	_privacy.pressed.connect(_open_privacy)
	_back.pressed.connect(_leave)
	# Android back is handled here (see `_notification`), so the engine must not quit on it.
	get_tree().set_quit_on_go_back(false)
	_back.grab_focus()


func _exit_tree() -> void:
	get_tree().set_quit_on_go_back(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_leave()


func _show_volume() -> void:
	_volume_label.text = "Volume %d%%" % roundi(Settings.master_volume * 100.0)


func _on_volume_changed(value: float) -> void:
	Settings.master_volume = value
	Settings.apply_audio()
	Settings.save_settings()
	_show_volume()


func _on_haptics_toggled(enabled: bool) -> void:
	Settings.haptics_enabled = enabled
	Settings.save_settings()


func _on_colour_safe_toggled(enabled: bool) -> void:
	Settings.colour_safe = enabled
	Settings.save_settings()


func _on_screen_shake_toggled(enabled: bool) -> void:
	Settings.screen_shake = enabled
	Settings.save_settings()


func _on_left_handed_toggled(enabled: bool) -> void:
	Settings.left_handed = enabled
	Settings.save_settings()


func _open_licenses() -> void:
	LicensesScreen.open(get_tree())


func _open_privacy() -> void:
	PrivacyScreen.open(get_tree())


func _leave() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)
