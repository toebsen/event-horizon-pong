class_name Hud
extends CanvasLayer
## Score, masses, toasts and the match-over panel. Display only.

signal restart_requested
signal menu_requested
signal next_requested

const GOAL_STAR_SIZE := 30.0

var _names := PackedStringArray(["YOU", "AI"])
var _toast_tween: Tween

@onready var _header: Control = %Header
@onready var _score_label: Label = %ScoreLabel
@onready var _target_label: Label = %TargetLabel
@onready var _mass_label: Label = %MassLabel
@onready var _toast_label: Label = %ToastLabel
@onready var _instruction_label: Label = %InstructionLabel
@onready var _game_over: Control = %GameOver
@onready var _result_label: Label = %ResultLabel
@onready var _goals_box: Control = %GoalsBox
@onready var _next_button: Button = %NextButton
@onready var _restart_button: Button = %RestartButton
@onready var _menu_button: Button = %MenuButton


func _ready() -> void:
	_toast_label.modulate.a = 0.0
	_game_over.visible = false
	_next_button.pressed.connect(func() -> void: next_requested.emit())
	_restart_button.pressed.connect(func() -> void: restart_requested.emit())
	_menu_button.pressed.connect(func() -> void: menu_requested.emit())


## Names shown beside the score for hole 0 and hole 1, the goals that win the match, and the AI's
## difficulty where the player chose one.
func setup(names: PackedStringArray, points_to_win: int, difficulty: String = "") -> void:
	_names = names
	_target_label.text = "first to %d" % points_to_win
	if difficulty != "":
		_target_label.text += " · " + difficulty


func set_score(score: PackedInt32Array) -> void:
	_score_label.text = "%s %d : %d %s" % [_names[0], score[0], score[1], _names[1]]


func set_masses(player_mass: float, opponent_mass: float) -> void:
	# Plain text: the default font has no ☉ glyph on every platform (e.g. web).
	_mass_label.text = "mass %d        mass %d" % [roundi(player_mass), roundi(opponent_mass)]


## The current tutorial instruction; empty hides it.
func set_instruction(text: String) -> void:
	_instruction_label.text = text
	_instruction_label.visible = text != ""


## For the tutorial: no score, and no masses either, since alone they read as the score.
func hide_scoreboard() -> void:
	_score_label.visible = false
	_target_label.visible = false
	_mass_label.visible = false


## Canvas y where the text at the top ends, safe area included. The camera keeps the field below
## it. The header has a minimum height, so the tutorial's changing instructions don't move it.
func header_bottom() -> float:
	return _header.get_global_rect().end.y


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
	# The winning goal's toast would show through the translucent panel.
	if _toast_tween:
		_toast_tween.kill()
	_toast_label.modulate.a = 0.0
	_game_over.visible = true


## Adds a campaign level's goals to the match-over panel, each lit if its bit is set in `mask`,
## and a Next button when the following level is open. The restart button reads `restart_text`.
func show_campaign_result(level: LevelDef, mask: int, has_next: bool, restart_text: String) -> void:
	for i in level.star_goals.size():
		var stars := StarRow.new()
		stars.name = "Stars"
		stars.star_size = GOAL_STAR_SIZE
		stars.configure(1, mask, i)
		stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var goal := Label.new()
		goal.text = level.star_goals[i].label
		goal.add_theme_font_size_override("font_size", 30)
		goal.add_theme_color_override(
			"font_color", Settings.palette().star_filled if StarRow.is_lit(mask, i) else StarRow.EMPTY_COLOR
		)
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 14)
		line.add_child(stars)
		line.add_child(goal)
		_goals_box.add_child(line)
	_goals_box.visible = true
	_next_button.visible = has_next
	_restart_button.text = restart_text
	if has_next:
		_next_button.grab_focus()
