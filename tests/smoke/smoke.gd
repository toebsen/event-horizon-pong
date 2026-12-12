extends SceneTree
## Headless smoke boot: runs a scene for N frames, then frees it and lets the engine settle
## before quitting, so teardown leaks surface too. Quitting with the scene still live would
## report its looping audio as leaked: the audio server releases a stopped playback only on a
## later step of its own mix thread. Headless frames are unthrottled, so the settle is
## measured in wall-clock time, not frames.
##   just smoke   (arguments after `--`: --scene=res://... --frames=120)

const SETTLE_MSEC := 500

var _frames_left: int = 120
var _scene: Node
var _freed_at_msec: int = -1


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
	if _frames_left <= 0 and _freed_at_msec < 0:
		_scene.queue_free()
		_freed_at_msec = Time.get_ticks_msec()
	return _freed_at_msec >= 0 and Time.get_ticks_msec() - _freed_at_msec >= SETTLE_MSEC
