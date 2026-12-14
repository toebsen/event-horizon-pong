extends Control
## Title screen: pick a difficulty and start a quick match.

const SETTINGS_SCENE := "res://src/game/settings/settings_screen.tscn"
const MATCH_SETTINGS_SCENE := "res://src/game/menu/match_settings.tscn"

@onready var _easy: Button = %EasyButton
@onready var _normal: Button = %NormalButton
@onready var _hard: Button = %HardButton
@onready var _tutorial: Button = %TutorialButton
@onready var _versus: Button = %VersusButton
@onready var _match_settings: Button = %MatchSettingsButton
@onready var _settings: Button = %SettingsButton


func _ready() -> void:
	_easy.pressed.connect(_start.bind("easy"))
	_normal.pressed.connect(_start.bind("normal"))
	_hard.pressed.connect(_start.bind("hard"))
	_versus.pressed.connect(_start_versus)
	_tutorial.pressed.connect(_start_tutorial)
	_match_settings.pressed.connect(get_tree().change_scene_to_file.bind(MATCH_SETTINGS_SCENE))
	_settings.pressed.connect(get_tree().change_scene_to_file.bind(SETTINGS_SCENE))
	_normal.grab_focus()


func _start(difficulty: String) -> void:
	Settings.difficulty = difficulty
	Settings.save_settings()
	Match.launch(get_tree(), MatchSetup.from_settings())


func _start_versus() -> void:
	Match.launch(get_tree(), MatchSetup.versus(MatchSetup.DEFAULT_CONFIG, Settings.match_rules()))


func _start_tutorial() -> void:
	Match.launch(get_tree(), MatchSetup.for_tutorial(MatchSetup.DEFAULT_CONFIG, MatchSetup.TUTORIAL_DEF))
