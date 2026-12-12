extends SceneTree
## Renders a scene for N frames and saves a PNG — lets agents/CI look at the game.
##   just screenshot [scene] [out] [frames]
## Arguments (after `--`): --scene=res://... --out=path.png --frames=180

var _frames_left: int = 180
var _out: String = "build/screenshot.png"


func _initialize() -> void:
	var scene_path := "res://src/game/match/match.tscn"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			scene_path = arg.trim_prefix("--scene=")
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--frames="):
			_frames_left = int(arg.trim_prefix("--frames="))
	var packed := load(scene_path) as PackedScene
	if packed == null:
		printerr("Cannot load scene: ", scene_path)
		quit(1)
		return
	root.add_child(packed.instantiate())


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
