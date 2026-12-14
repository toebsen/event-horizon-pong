extends SceneTree
## Renders a scene for N frames and saves a PNG — lets agents/CI look at the game.
##   just screenshot [scene] [out] [frames]
## Arguments (after `--`): --scene=res://... --out=path.png --frames=180
## Match scenes also take --set=name=value (repeatable) to override SimConfig fields, e.g.
## --set=instant_gravity=true --set=horizons=false. Run it with `just godot` to pass them.

var _frames_left: int = 180
var _out: String = "build/screenshot.png"
var _overrides: Dictionary = {}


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
	var packed := load(scene_path) as PackedScene
	if packed == null:
		printerr("Cannot load scene: ", scene_path)
		quit(1)
		return
	var instance := packed.instantiate()
	if not _overrides.is_empty():
		# Loaded at run time: MatchSetup needs the autoloads, which a `-s` script cannot compile against.
		var setup_script: GDScript = load("res://src/game/match/match_setup.gd")
		var base := load("res://config/default_sim_config.tres") as SimConfig
		var setup: Variant = setup_script.call(
			"vs_ai", base.with_overrides(_overrides), MatchRules.new(), AIProfile.new()
		)
		instance.set("setup", setup)
	root.add_child(instance)


func _process(_delta: float) -> bool:
	_frames_left -= 1
	if _frames_left > 0:
		return false
	var image: Image = root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_out.get_base_dir())
	var err := image.save_png(_out)
	print("Saved %s (%dx%d): %s" % [_out, image.get_width(), image.get_height(), error_string(err)])
	quit(0 if err == OK else 1)
	return true
