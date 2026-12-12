extends SceneTree
## Headless smoke boot: runs a scene for N frames, then frees it and lets the engine settle a
## few frames before quitting, so teardown leaks surface too. Quitting with the scene still
## live would report its looping audio as leaked: the audio server releases a stopped
## playback only on a later mix step.
##   just smoke   (arguments after `--`: --scene=res://... --frames=120)

const SETTLE_FRAMES := 10

var _frames_left: int = 120
var _scene: Node


func _initialize() -> void:
	var scene_path := "res://src/game/match/match.tscn"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			scene_path = arg.trim_prefix("--scene=")
		elif arg.begins_with("--frames="):
			_frames_left = int(arg.trim_prefix("--frames="))
	var packed := load(scene_path) as PackedScene
	if packed == null:
		printerr("Cannot load scene: ", scene_path)
		quit(1)
		return
	_scene = packed.instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	_frames_left -= 1
	if _frames_left == 0:
		_scene.queue_free()
	return _frames_left <= -SETTLE_FRAMES
