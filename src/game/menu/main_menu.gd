extends Control
## Title screen: pick a difficulty and start a quick match.

const MATCH_SETTINGS_SCENE := "res://src/game/menu/match_settings.tscn"

@onready var _easy: Button = %EasyButton
@onready var _normal: Button = %NormalButton
@onready var _hard: Button = %HardButton
@onready var _match_settings: Button = %MatchSettingsButton
@onready var _haptics: CheckButton = %HapticsToggle


func _ready() -> void:
	_easy.pressed.connect(_start.bind("easy"))
	_normal.pressed.connect(_start.bind("normal"))
	_hard.pressed.connect(_start.bind("hard"))
	_match_settings.pressed.connect(get_tree().change_scene_to_file.bind(MATCH_SETTINGS_SCENE))
	_haptics.button_pressed = Settings.haptics_enabled
	_haptics.toggled.connect(_on_haptics_toggled)
	_normal.grab_focus()


func _start(difficulty: String) -> void:
	Settings.difficulty = difficulty
	Settings.save_settings()
	Match.launch(get_tree(), MatchSetup.from_settings())


func _on_haptics_toggled(enabled: bool) -> void:
	Settings.haptics_enabled = enabled
	Settings.save_settings()
