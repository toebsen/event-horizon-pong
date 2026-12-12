class_name Hud
extends CanvasLayer
## Score, masses, toasts and the match-over panel. Display only.

signal restart_requested
signal menu_requested

const PLAYER_COLOR := Color("ff9a55")
const OPPONENT_COLOR := Color("55e0ff")

var _toast_tween: Tween

@onready var _score_label: Label = %ScoreLabel
@onready var _mass_label: Label = %MassLabel
@onready var _toast_label: Label = %ToastLabel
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


func set_score(score: PackedInt32Array) -> void:
	_score_label.text = "YOU %d : %d AI" % [score[0], score[1]]


func set_masses(player_mass: float, opponent_mass: float) -> void:
	# Plain text: the default font has no ☉ glyph on every platform (e.g. web).
	_mass_label.text = "mass %d        mass %d" % [roundi(player_mass), roundi(opponent_mass)]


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


func show_match_over(player_won: bool) -> void:
	_result_label.text = "YOU WIN!" if player_won else "AI WINS"
	_result_label.add_theme_color_override("font_color", PLAYER_COLOR if player_won else OPPONENT_COLOR)
	_game_over.visible = true
