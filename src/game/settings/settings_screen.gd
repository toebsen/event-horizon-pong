class_name SettingsScreen
extends Control
## Player settings: sound volume, haptics and the left-handed touch offset. Changes apply and
## save straight away.

const MENU_SCENE := "res://src/game/menu/main_menu.tscn"

@onready var _volume: HSlider = %VolumeSlider
@onready var _volume_label: Label = %VolumeLabel
@onready var _haptics: CheckButton = %HapticsToggle
@onready var _left_handed: CheckButton = %LeftHandedToggle
@onready var _back: Button = %BackButton


func _ready() -> void:
	_volume.value = Settings.master_volume
	_haptics.button_pressed = Settings.haptics_enabled
	_left_handed.button_pressed = Settings.left_handed
	_show_volume()
	_volume.value_changed.connect(_on_volume_changed)
	_haptics.toggled.connect(_on_haptics_toggled)
	_left_handed.toggled.connect(_on_left_handed_toggled)
	_back.pressed.connect(_leave)
	_back.grab_focus()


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


func _on_left_handed_toggled(enabled: bool) -> void:
	Settings.left_handed = enabled
	Settings.save_settings()


func _leave() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)
