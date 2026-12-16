extends SceneTree
## Renders a scene for N frames and saves a PNG — lets agents/CI look at the game.
##   just screenshot [scene] [out] [frames]
## Arguments (after `--`): --scene=res://... --out=path.png --frames=180
## Match scenes also take --set=name=value (repeatable) to override SimConfig fields, e.g.
## --set=instant_gravity=true --set=horizons=false. Run it with `just godot` to pass them.
## --colour-safe draws with the colour-blind safe palette; without it the standard one, whatever the
## saved settings say (nothing is saved). Needs the autoloads, so run it with `just godot`.
## Campaign: --level=<id> plays that level (the intro card shows), --result=win|lose ends it at
## once, --skip-intro plays it without the cards, and --stars=<id>=<mask> (repeatable) fakes
## progress for the campaign screen. The real save is never read or written: Progress starts
## empty and saves to a scratch file that is deleted at the end. Needs the autoloads, so run it
## with `just godot`.

const SETUP_SCRIPT := "res://src/game/match/match_setup.gd"
const BASE_CONFIG := "res://config/default_sim_config.tres"
const SCRATCH_PROGRESS := "user://capture_progress.cfg"

var _frames_left: int = 180
var _out: String = "build/screenshot.png"
var _overrides: Dictionary = {}
var _level_id: String = ""
var _result: String = ""
var _skip_intro := false
var _colour_safe := false
var _stars: Dictionary = {}
var _instance: Node


func _initialize() -> void:
	var scene_path := "res://src/game/match/match.tscn"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			scene_path = arg.trim_prefix("--scene=")
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--frames="):
			_frames_left = int(arg.trim_prefix("--frames="))
		elif arg.begins_with("--set="):
			var pair := arg.trim_prefix("--set=").split("=", true, 1)
			_overrides[pair[0]] = str_to_var(pair[1])
		elif arg.begins_with("--level="):
			_level_id = arg.trim_prefix("--level=")
			scene_path = "res://src/game/match/match.tscn"
		elif arg == "--colour-safe":
			_colour_safe = true
		elif arg == "--skip-intro":
			_skip_intro = true
		elif arg.begins_with("--result="):
			_result = arg.trim_prefix("--result=")
		elif arg.begins_with("--stars="):
			var pair := arg.trim_prefix("--stars=").split("=", true, 1)
			_stars[pair[0]] = int(pair[1])
	if not _overrides.is_empty() and _level_id != "":
		printerr("--set cannot be combined with --level: a level sets its own rules")
		quit(1)
		return
	var packed := load(scene_path) as PackedScene
	if packed == null:
		printerr("Cannot load scene: ", scene_path)
		quit(1)
		return
	var instance := packed.instantiate()
	if not _overrides.is_empty():
		# Loaded at run time: MatchSetup needs the autoloads, which a `-s` script cannot compile against.
		var setup_script: GDScript = load(SETUP_SCRIPT)
		var base := load(BASE_CONFIG) as SimConfig
		var errors := base.override_errors(_overrides)
		if not errors.is_empty():
			printerr("Bad --set: ", ", ".join(errors))
			quit(1)
			return
		var setup: Variant = setup_script.call(
			"vs_ai", base.with_overrides(_overrides), MatchRules.new(), AIProfile.new()
		)
		instance.set("setup", setup)
	if _level_id != "":
		_set_level(instance)
	_instance = instance


func _set_level(instance: Node) -> void:
	var setup_script: GDScript = load(SETUP_SCRIPT)
	var campaign: Resource = setup_script.get("CAMPAIGN")
	for level: Resource in campaign.call("levels"):
		if str(level.get("id")) == _level_id:
			var setup: Variant = setup_script.call("campaign_level", level)
			setup.set("intro_seen", _skip_intro or _result != "")
			instance.set("setup", setup)
			return
	printerr("Unknown level: ", _level_id)


## Plays the match to its end: the player (win) or the opponent (lose) scores every point.
func _finish_match(instance: Node) -> void:
	var sim: GravitySim = instance.get("sim")
	var scorer := GravitySim.PLAYER if _result == "win" else GravitySim.OPPONENT
	for _i in sim.cfg.points_to_win:
		ForcedGoal.aim(sim, scorer)
		instance.call("_physics_process", 1.0 / 60.0)


func _process(_delta: float) -> bool:
	if _instance.get_parent() == null:
		# Added on the first frame: the autoloads load their saved data after _initialize.
		var progress := root.get_node("Progress")
		progress.set("path", SCRATCH_PROGRESS)
		root.get_node("Settings").set("colour_safe", _colour_safe)
		progress.call("load_progress")  # the scratch file does not exist: start empty
		for id: String in _stars:
			progress.get("model").record(StringName(id), _stars[id])
		root.add_child(_instance)
	_frames_left -= 1
	if _result != "" and _frames_left == 20:
		_finish_match(_instance)  # the match builds its simulation in _ready, a frame after add_child
	if _frames_left > 0:
		return false
	var image: Image = root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_out.get_base_dir())
	DirAccess.remove_absolute(SCRATCH_PROGRESS)
	var err := image.save_png(_out)
	print("Saved %s (%dx%d): %s" % [_out, image.get_width(), image.get_height(), error_string(err)])
	quit(0 if err == OK else 1)
	return true
