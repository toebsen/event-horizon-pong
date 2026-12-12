extends Node3D
## Match scene controller: owns the simulation, wires controllers and views.
##
## Frame flow:
##   _physics_process (fixed 60 Hz): input → AI → sim.step()
##   _process (render rate):         views read sim state
## Gameplay rules live in src/core; this script only orchestrates.

const MENU_SCENE := "res://src/game/menu/main_menu.tscn"
# Hole colours are set on the view instances in match.tscn (views build their
# materials in their own _ready, which runs before this one).
const PLAYER_COLOR := Color("ff8a3d")
const OPPONENT_COLOR := Color("3dd9ff")
const PLAYER_TOAST := Color("ff9a55")
const OPPONENT_TOAST := Color("55e0ff")

@export var sim_config: SimConfig = preload("res://config/default_sim_config.tres")
## Leave empty to use the difficulty chosen in Settings.
@export var ai_profile_override: AIProfile

var sim: GravitySim
var ai: PlannerAI

@onready var _grid: SpacetimeGrid = $SpacetimeGrid
@onready var _arena: ArenaLines = $ArenaLines
@onready var _player_view: BlackHoleView = $PlayerHole
@onready var _opponent_view: BlackHoleView = $OpponentHole
@onready var _comet_view: CometView = $Comet
@onready var _camera: FieldCamera = $FieldCamera
@onready var _control: PlayerControl = $PlayerControl
@onready var _hud: Hud = $Hud
@onready var _pause_menu: PauseMenu = $PauseMenu


func _ready() -> void:
	sim = GravitySim.new(sim_config, 1.0 / float(Engine.physics_ticks_per_second))
	var profile: AIProfile = ai_profile_override if ai_profile_override else Settings.ai_profile()
	ai = PlannerAI.new(profile, GravitySim.OPPONENT)
	ai.attach(sim)

	_grid.setup(sim)
	_arena.setup(sim.cfg, PLAYER_COLOR, OPPONENT_COLOR)
	_control.camera = _camera

	sim.swallowed.connect(_on_swallowed)
	sim.spat.connect(_on_spat)
	sim.goal_scored.connect(_on_goal_scored)
	sim.match_over.connect(_on_match_over)
	_hud.restart_requested.connect(_restart)
	_hud.menu_requested.connect(_quit_to_menu)
	_pause_menu.restart_requested.connect(_restart)
	_pause_menu.quit_requested.connect(_quit_to_menu)

	_hud.set_score(sim.score)
	Events.match_started.emit()


func _physics_process(delta: float) -> void:
	_control.apply(sim)
	ai.update(sim)
	sim.step(delta)


func _process(delta: float) -> void:
	_grid.update_from(sim)
	_player_view.update_from(sim, GravitySim.PLAYER, delta)
	_opponent_view.update_from(sim, GravitySim.OPPONENT, delta)
	_comet_view.update_from(sim)
	_hud.set_masses(sim.holes[0].mass, sim.holes[1].mass)


func _on_swallowed(hole_index: int) -> void:
	if hole_index == GravitySim.PLAYER:
		_hud.toast("SWALLOWED! aim & SPIT", PLAYER_TOAST)
		Settings.vibrate(80)
	else:
		_hud.toast("AI swallowed it…", OPPONENT_TOAST)
	Events.comet_swallowed.emit(hole_index)


func _on_spat(hole_index: int) -> void:
	if hole_index == GravitySim.PLAYER:
		_hud.toast("PTOO!", PLAYER_TOAST)
		Settings.vibrate(40)
	else:
		_hud.toast("AI spits!", OPPONENT_TOAST)
	Events.comet_spat.emit(hole_index)


func _on_goal_scored(scorer_index: int) -> void:
	_hud.set_score(sim.score)
	if scorer_index == GravitySim.PLAYER:
		_hud.toast("GOAL!", PLAYER_TOAST)
	else:
		_hud.toast("AI scores", OPPONENT_TOAST)
	Events.goal_scored.emit(scorer_index)
	Events.score_changed.emit(sim.score)


func _restart() -> void:
	get_tree().reload_current_scene()


func _quit_to_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)


func _on_match_over(winner_index: int) -> void:
	_pause_menu.enabled = false
	_hud.show_match_over(winner_index == GravitySim.PLAYER)
	Events.match_ended.emit(winner_index)
