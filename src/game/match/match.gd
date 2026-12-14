class_name Match
extends Node3D
## Match scene controller: owns the simulation, wires controllers and views.
##
## Frame flow:
##   _physics_process (fixed 60 Hz): input → AI → sim.step()
##   _process (render rate):         views read sim state
## Gameplay rules live in src/core; this script only orchestrates.

const MENU_SCENE := "res://src/game/menu/main_menu.tscn"
const CAMPAIGN_SCENE := "res://src/game/menu/campaign_screen.tscn"
## Loaded by path when needed: a `preload` of this scene from its own script would be cyclic.
const MATCH_SCENE := "res://src/game/match/match.tscn"
const DIRECTOR_SCENE := preload("res://src/game/tutorial/tutorial_director.tscn")
const CARD_SCENE := preload("res://src/game/ui/fact_card.tscn")
# Hole colours are set on the view instances in match.tscn (views build their
# materials in their own _ready, which runs before this one).
# Editor Debugger > Monitors graphs these (max ms over the PerfStats window).
const MONITOR_AI := &"game/ai_ms"
const MONITOR_SIM := &"game/sim_ms"
const PLAYER_COLOR := Color("ff8a3d")
const OPPONENT_COLOR := Color("3dd9ff")
const PLAYER_TOAST := Color("ff9a55")
const OPPONENT_TOAST := Color("55e0ff")

## What to play. Set before the scene enters the tree; empty means the saved settings.
var setup: MatchSetup
var sim: GravitySim
var perf := PerfStats.new()

var _controls: Array[PlayerControl] = []
var _ais: Array[PlannerAI] = []
var _director: TutorialDirector
var _card: FactCard
## Campaign intro cards still to show, each as [title, body, button text].
var _intro_cards: Array[PackedStringArray] = []
## Display names of hole 0 and hole 1.
var _names: PackedStringArray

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
	if setup == null:
		setup = MatchSetup.from_settings()
	sim = GravitySim.new(setup.config, 1.0 / float(Engine.physics_ticks_per_second))
	var humans := setup.human_holes()
	_names = PackedStringArray(["P1", "P2"]) if humans.size() > 1 else PackedStringArray(["YOU", "AI"])
	for hole_index in sim.holes.size():
		if hole_index in humans:
			_add_control(hole_index)
		elif setup.ai_profile != null:
			var planner := PlannerAI.new(setup.ai_profile, hole_index)
			planner.attach(sim)
			_ais.append(planner)

	_grid.setup(sim)
	_wells.setup(sim.cfg)
	_player_view.setup(sim.cfg)
	_opponent_view.setup(sim.cfg)
	_arena.setup(sim.cfg, PLAYER_COLOR, OPPONENT_COLOR)
	_haptics.setup(humans)
	_hud.setup(_names)
	_hud.set_hint(_hint_text(humans.size() > 1, sim.cfg.horizons))
	if setup.mode == MatchSetup.Mode.TUTORIAL:
		_start_tutorial()

	sim.swallowed.connect(_on_swallowed)
	sim.spat.connect(_on_spat)
	sim.goal_scored.connect(_on_goal_scored)
	sim.wave_emitted.connect(_on_wave_emitted)
	sim.match_over.connect(_on_match_over)
	_hud.restart_requested.connect(_restart)
	_hud.menu_requested.connect(_quit_to_menu)
	_hud.next_requested.connect(_play_next)
	_pause_menu.restart_requested.connect(_restart)
	_pause_menu.quit_requested.connect(_quit_to_menu)

	_hud.set_score(sim.score)
	if setup.mode == MatchSetup.Mode.CAMPAIGN:
		_start_campaign()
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
	_hud.set_masses(sim.holes[0].mass, sim.holes[1].mass)
	_audio.set_masses(sim.holes[0].mass, sim.holes[1].mass, sim.cfg.base_mass)
	_haptics.update_from(sim)


func _on_swallowed(hole_index: int) -> void:
	if _is_versus():
		_hud.toast("%s captured it! aim & SPIT" % _names[hole_index], _toast_color(hole_index))
	elif hole_index == GravitySim.PLAYER:
		_hud.toast("CAPTURED! aim & SPIT", PLAYER_TOAST)
	else:
		_hud.toast("AI captured it…", OPPONENT_TOAST)
	Events.comet_swallowed.emit(hole_index)


func _on_spat(hole_index: int) -> void:
	if _is_versus():
		_hud.toast("%s spits!" % _names[hole_index], _toast_color(hole_index))
	elif hole_index == GravitySim.PLAYER:
		_hud.toast("PTOO!", PLAYER_TOAST)
	else:
		_hud.toast("AI spits!", OPPONENT_TOAST)
	Events.comet_spat.emit(hole_index)


func _on_goal_scored(scorer_index: int) -> void:
	_hud.set_score(sim.score)
	if setup.mode == MatchSetup.Mode.TUTORIAL:
		pass  # goals don't matter in the tutorial: the next comet comes when a lesson asks
	elif _is_versus():
		_hud.toast("%s scores!" % _names[scorer_index], _toast_color(scorer_index))
	elif scorer_index == GravitySim.PLAYER:
		_hud.toast("GOAL!", PLAYER_TOAST)
	else:
		_hud.toast("AI scores", OPPONENT_TOAST)
	Events.goal_scored.emit(scorer_index)
	Events.score_changed.emit(sim.score)


func _on_wave_emitted(origin: Vector2, amplitude: float) -> void:
	Events.wave_emitted.emit(origin, amplitude)


func _restart() -> void:
	launch(get_tree(), setup)


func _quit_to_menu() -> void:
	var is_campaign := setup.mode == MatchSetup.Mode.CAMPAIGN
	get_tree().change_scene_to_file(CAMPAIGN_SCENE if is_campaign else MENU_SCENE)


func _play_next() -> void:
	var next := MatchSetup.CAMPAIGN.next_level(setup.level)
	launch(get_tree(), MatchSetup.for_level(MatchSetup.DEFAULT_CONFIG, MatchSetup.CAMPAIGN, next))


func _on_match_over(winner_index: int) -> void:
	_pause_menu.enabled = false
	if _is_versus():
		_hud.show_match_over("%s WINS!" % _names[winner_index], _toast_color(winner_index))
	elif winner_index == GravitySim.PLAYER:
		_hud.show_match_over("YOU WIN!", PLAYER_TOAST)
	else:
		_hud.show_match_over("AI WINS", OPPONENT_TOAST)
	if setup.mode == MatchSetup.Mode.CAMPAIGN:
		_record_campaign_result()
	Events.match_ended.emit(winner_index)


## Keeps the stars this match earned and tells the HUD which goals were met and what comes next.
func _record_campaign_result() -> void:
	var mask := setup.level.stars_earned(sim)
	if Progress.model.record(setup.level.id, mask):
		Progress.save_progress()
	var next := MatchSetup.CAMPAIGN.next_level(setup.level)
	var has_next := next != null and Progress.model.is_unlocked(MatchSetup.CAMPAIGN, next)
	_hud.show_campaign_result(setup.level, mask, has_next)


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


static func _toast_color(hole_index: int) -> Color:
	return PLAYER_TOAST if hole_index == GravitySim.PLAYER else OPPONENT_TOAST


static func _hint_text(versus: bool, horizons: bool) -> String:
	if versus:
		return "Drag in your half to steer · lift your finger to SPIT\nP1: arrows + Enter   P2: WASD + Space"
	if not horizons:
		return "Drag to steer · bend the comet past the AI"
	return "Drag to steer · captured it? move sideways to aim, lift finger / Space to SPIT"


func _start_tutorial() -> void:
	_director = DIRECTOR_SCENE.instantiate() as TutorialDirector
	add_child(_director)
	_director.setup(setup.tutorial, sim, _hud)
	_director.card_opened.connect(_on_card_opened)
	_director.card_closed.connect(_on_card_closed)
	_director.finished.connect(_quit_to_menu)
	_hud.set_score_visible(false)


## Opens the chapter intro (before the chapter's first level only), then the level's card.
func _start_campaign() -> void:
	_card = CARD_SCENE.instantiate() as FactCard
	add_child(_card)
	_card.opened.connect(_on_card_opened)
	_card.closed.connect(_on_card_closed)
	_card.closed.connect(_show_next_intro)
	if setup.intro_seen:
		return
	setup.intro_seen = true
	var chapter := MatchSetup.CAMPAIGN.chapter_of(setup.level)
	if chapter.levels[0] == setup.level:
		_intro_cards.append(PackedStringArray([chapter.title, chapter.intro, "Continue"]))
	var number := MatchSetup.CAMPAIGN.number_of(setup.level)
	_intro_cards.append(PackedStringArray(["%s %s" % [number, setup.level.title], setup.level.intro, "Play"]))
	_show_next_intro()


func _show_next_intro() -> void:
	if _intro_cards.is_empty():
		return
	var card: PackedStringArray = _intro_cards.pop_front()
	_card.open(card[0], card[1], FactCard.NO_DIAGRAM, card[2])


## The pause menu must be off before the tree pauses: disabling it resumes the game.
func _on_card_opened() -> void:
	_pause_menu.enabled = false
	get_tree().paused = true


func _on_card_closed() -> void:
	get_tree().paused = false
	_pause_menu.enabled = true
