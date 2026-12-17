class_name Match
extends Node3D
## Match scene controller: owns the simulation, wires controllers and views.
##
## Frame flow:
##   _physics_process (fixed 60 Hz): input → AI → sim.step()
##   _process (render rate):         views read sim state
## Gameplay rules live in src/core; this script only orchestrates.

## Loaded by path when needed: a `preload` of this scene from its own script would be cyclic.
const MATCH_SCENE := "res://src/game/match/match.tscn"
const TUTORIAL_DIRECTOR_SCENE := preload("res://src/game/tutorial/tutorial_director.tscn")
const CAMPAIGN_DIRECTOR_SCENE := preload("res://src/game/campaign/campaign_director.tscn")
const DAILY_DIRECTOR_SCENE := preload("res://src/game/daily/daily_director.tscn")
# Editor Debugger > Monitors graphs these (max ms over the PerfStats window).
const MONITOR_AI := &"game/ai_ms"
const MONITOR_SIM := &"game/sim_ms"

## What to play. Set before the scene enters the tree; empty means the saved settings.
var setup: MatchSetup
var sim: GravitySim
var perf := PerfStats.new()

var _palette: Palette

var _controls: Array[PlayerControl] = []
var _ais: Array[PlannerAI] = []
## Runs the tutorial, the campaign level or the daily anomaly. Null in the other modes.
var _director: MatchDirector
## Display names of hole 0 and hole 1.
var _names: PackedStringArray
## Debug builds only; null in release.
var _recorder: MatchRecorder

@onready var _grid: SpacetimeGrid = $SpacetimeGrid
@onready var _arena: ArenaLines = $ArenaLines
@onready var _wells: WellView = $Wells
@onready var _player_view: BlackHoleView = $PlayerHole
@onready var _opponent_view: BlackHoleView = $OpponentHole
@onready var _comet_view: CometView = $Comet
@onready var _camera: FieldCamera = $FieldCamera
@onready var _hud: Hud = $Hud
@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _perf_overlay: PerfOverlay = $PerfOverlay
@onready var _audio: GameAudio = $GameAudio
@onready var _haptics: GameHaptics = $GameHaptics


func _ready() -> void:
	MenuMusic.fade_out(MenuMusic.config.menu_theme_fade_seconds)
	if setup == null:
		setup = MatchSetup.from_settings()
	sim = GravitySim.new(setup.config, 1.0 / float(Engine.physics_ticks_per_second))
	var humans := setup.human_holes()
	_names = PackedStringArray(["P1", "P2"]) if humans.size() > 1 else PackedStringArray(["YOU", "AI"])
	for hole_index in sim.holes.size():
		if hole_index in humans:
			_add_control(hole_index)
		elif setup.ai_profile != null:
			# A fixed config seed (the daily anomaly) seeds the AI too, so its noise is the same
			# for everyone; 0 keeps it random.
			var planner := PlannerAI.new(setup.ai_profile, hole_index, setup.config.rng_seed)
			planner.attach(sim)
			_ais.append(planner)

	_palette = Settings.palette()
	_camera.shake_enabled = Settings.screen_shake
	_grid.setup(sim, _palette)
	_wells.setup(sim.cfg)
	_player_view.setup(sim.cfg, _palette.player)
	_opponent_view.setup(sim.cfg, _palette.opponent)
	_comet_view.setup(_palette)
	_arena.setup(sim.cfg, _palette)
	_haptics.setup(humans)
	var chosen_ai := setup.ai_profile if setup.mode == MatchSetup.Mode.VS_AI else null
	_hud.setup(_names, sim.cfg.points_to_win, chosen_ai.display_name if chosen_ai != null else "")
	_hud.set_hint(_hint_text(humans.size() > 1, sim.cfg.horizons))

	sim.swallowed.connect(_on_swallowed)
	sim.spat.connect(_on_spat)
	sim.goal_scored.connect(_on_goal_scored)
	sim.wave_emitted.connect(_on_wave_emitted)
	sim.match_over.connect(_on_match_over)
	_hud.restart_requested.connect(_restart)
	_hud.menu_requested.connect(_quit_to_menu)
	_pause_menu.restart_requested.connect(_restart)
	_pause_menu.quit_requested.connect(_quit_to_menu)

	_hud.set_score(sim.score)
	_director = _make_director()
	if _director != null:
		add_child(_director)
		_director.card_opened.connect(_on_card_opened)
		_director.card_closed.connect(_on_card_closed)
		_director.finished.connect(_quit_to_menu)
		_director.setup(setup, sim, _hud)
	if _should_record():
		_recorder = MatchRecorder.new()
		_recorder.start(
			sim, _recording_label(), setup.ai_profile.display_name if setup.ai_profile else "none"
		)
	_perf_overlay.stats = perf
	Performance.add_custom_monitor(MONITOR_AI, perf.max_value.bind(&"ai"))
	Performance.add_custom_monitor(MONITOR_SIM, perf.max_value.bind(&"sim"))
	Events.match_started.emit()


## Replaces the running scene with a new match.
static func launch(tree: SceneTree, match_setup: MatchSetup) -> void:
	var scene := load(MATCH_SCENE) as PackedScene
	var node := scene.instantiate() as Match
	node.setup = match_setup
	tree.change_scene_to_node(node)


func _exit_tree() -> void:
	if _recorder != null:
		_recorder.save()
	Performance.remove_custom_monitor(MONITOR_AI)
	Performance.remove_custom_monitor(MONITOR_SIM)


func _physics_process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	for control in _controls:
		control.apply(sim)
	var t1 := Time.get_ticks_usec()
	for planner in _ais:
		planner.update(sim)
	if _director != null:
		_director.update(sim)
	var t2 := Time.get_ticks_usec()
	sim.step(delta)
	if _recorder != null:
		_recorder.record(sim)
	var t3 := Time.get_ticks_usec()
	perf.record(&"input", (t1 - t0) / 1000.0)
	perf.record(&"ai", (t2 - t1) / 1000.0)
	perf.record(&"sim", (t3 - t2) / 1000.0)


func _process(delta: float) -> void:
	_grid.update_from(sim)
	_wells.update_from(sim)
	_player_view.update_from(sim, GravitySim.PLAYER, delta)
	_opponent_view.update_from(sim, GravitySim.OPPONENT, delta)
	_comet_view.update_from(sim)
	_camera.update_from(sim, sim.holes[GravitySim.PLAYER].position, delta)
	_hud.set_masses(sim.holes[0].mass, sim.holes[1].mass)
	_audio.set_masses(sim.holes[0].mass, sim.holes[1].mass, sim.cfg.base_mass)
	_haptics.update_from(sim)


func _on_swallowed(hole_index: int) -> void:
	_toast(hole_index, "%s captured it! aim & SPIT", "CAPTURED! aim & SPIT", "AI captured it…")
	Events.comet_swallowed.emit(hole_index)


func _on_spat(hole_index: int) -> void:
	_toast(hole_index, "%s spits!", "PTOO!", "AI spits!")
	Events.comet_spat.emit(hole_index)


func _on_goal_scored(scorer_index: int) -> void:
	_hud.set_score(sim.score)
	# The tutorial has no visible score, so it says what a goal is.
	if setup.mode == MatchSetup.Mode.TUTORIAL:
		_toast(scorer_index, "", "GOAL!\nover the far line", "AI scores\nover your line")
	else:
		_toast(scorer_index, "%s scores!", "GOAL!", "AI scores")
	Events.goal_scored.emit(scorer_index)
	Events.score_changed.emit(sim.score)


func _on_wave_emitted(origin: Vector2, amplitude: float) -> void:
	Events.wave_emitted.emit(origin, amplitude)


func _notification(what: int) -> void:
	# Android may kill a backgrounded app without freeing the tree.
	if what == NOTIFICATION_APPLICATION_PAUSED and _recorder != null:
		_recorder.save()


## Debug builds record real matches. Headless runs (tests, smoke boot) and the tutorial would only
## rotate the playtest recordings out.
func _should_record() -> bool:
	return (
		OS.is_debug_build()
		and DisplayServer.get_name() != "headless"
		and setup.mode != MatchSetup.Mode.TUTORIAL
	)


func _recording_label() -> String:
	if setup.level != null:
		return String(setup.level.id)
	return MatchSetup.Mode.keys()[setup.mode].to_lower()


func _restart() -> void:
	launch(get_tree(), setup)


func _quit_to_menu() -> void:
	get_tree().change_scene_to_file(setup.exit_scene())


func _on_match_over(winner_index: int) -> void:
	_pause_menu.enabled = false
	_hud.show_match_over(_line(winner_index, "%s WINS!", "YOU WIN!", "AI WINS"), _toast_color(winner_index))
	if _director != null:
		_director.match_over(sim)
	Events.match_ended.emit(winner_index)


func _add_control(hole_index: int) -> void:
	var control := PlayerControl.new()
	control.hole_index = hole_index
	control.camera = _camera
	control.left_handed = Settings.left_handed
	control.actions = setup.control_actions(hole_index)
	control.touch_region = setup.touch_region(hole_index)
	add_child(control)
	_controls.append(control)


func _is_versus() -> bool:
	return setup.human_holes().size() > 1


func _toast(hole_index: int, versus: String, mine: String, theirs: String) -> void:
	_hud.toast(_line(hole_index, versus, mine, theirs), _toast_color(hole_index))


## What the HUD says about hole `hole_index`: `versus` with the hole's name in local versus, else
## `mine` for the player's hole and `theirs` for the AI's.
func _line(hole_index: int, versus: String, mine: String, theirs: String) -> String:
	if _is_versus():
		return versus % _names[hole_index]
	return mine if hole_index == GravitySim.PLAYER else theirs


func _toast_color(hole_index: int) -> Color:
	return _palette.player_text if hole_index == GravitySim.PLAYER else _palette.opponent_text


static func _hint_text(versus: bool, horizons: bool) -> String:
	if versus:
		return "Drag in your half to steer · lift your finger to SPIT\nP1: arrows + Enter   P2: WASD + Space"
	if not horizons:
		return "Drag to steer · bend the comet past the AI"
	return "Drag to steer · captured it? move sideways to aim, lift finger / Space to SPIT"


func _make_director() -> MatchDirector:
	match setup.mode:
		MatchSetup.Mode.TUTORIAL:
			return TUTORIAL_DIRECTOR_SCENE.instantiate() as MatchDirector
		MatchSetup.Mode.CAMPAIGN:
			return CAMPAIGN_DIRECTOR_SCENE.instantiate() as MatchDirector
		MatchSetup.Mode.DAILY:
			return DAILY_DIRECTOR_SCENE.instantiate() as MatchDirector
	return null


## The pause menu must be off before the tree pauses: disabling it resumes the game.
func _on_card_opened() -> void:
	_pause_menu.enabled = false
	get_tree().paused = true


func _on_card_closed() -> void:
	get_tree().paused = false
	_pause_menu.enabled = true
