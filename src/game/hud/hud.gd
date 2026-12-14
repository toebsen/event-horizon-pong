class_name Hud
extends CanvasLayer
## Score, masses, toasts and the match-over panel. Display only.

signal restart_requested
signal menu_requested

var _names := PackedStringArray(["YOU", "AI"])
var _toast_tween: Tween

@onready var _score_label: Label = %ScoreLabel
@onready var _mass_label: Label = %MassLabel
@onready var _toast_label: Label = %ToastLabel
@onready var _instruction_label: Label = %InstructionLabel
@onready var _hint_label: Label = %HintLabel
@onready var _game_over: Control = %GameOver
@onready var _result_label: Label = %ResultLabel
@onready var _restart_button: Button = %RestartButton
@onready var _menu_button: Button = %MenuButton


func _ready() -> void:
	_toast_label.modulate.a = 0.0
	_game_over.visible = false
	_restart_button.pressed.connect(func() -> void: restart_requested.emit())
	_menu_button.pressed.connect(func() -> void: menu_requested.emit())


## Names shown beside the score for hole 0 and hole 1.
func setup(names: PackedStringArray) -> void:
	_names = names


func set_score(score: PackedInt32Array) -> void:
	_score_label.text = "%s %d : %d %s" % [_names[0], score[0], score[1], _names[1]]


func set_masses(player_mass: float, opponent_mass: float) -> void:
	# Plain text: the default font has no ☉ glyph on every platform (e.g. web).
	_mass_label.text = "mass %d        mass %d" % [roundi(player_mass), roundi(opponent_mass)]


## The current tutorial instruction; empty hides it.
func set_instruction(text: String) -> void:
	_instruction_label.text = text
	_instruction_label.visible = text != ""


func set_score_visible(shown: bool) -> void:
	_score_label.visible = shown


func set_hint(text: String) -> void:
	_hint_label.text = text


func toast(text: String, color: Color) -> void:
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", color)
	_toast_label.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(0.6)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 1.0)


func show_match_over(text: String, color: Color) -> void:
	_result_label.text = text
	_result_label.add_theme_color_override("font_color", color)
	_game_over.visible = true
