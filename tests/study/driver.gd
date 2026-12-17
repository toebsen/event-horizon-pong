extends SceneTree
## The phone of a player study: runs the real game and advances it only while a command from
## `tools/player_study/phone.py` is being carried out. Started by `just study` with --fixed-fps 60,
## so one frame is one physics tick and the waits between commands are invisible to the game.

## Size of each of the four small pictures shown for a longer action.
const THUMB := Vector2i(180, 320)

var _peer := StreamPeerTCP.new()
var _dir: String
var _ready_done := false
var _frame := 0
var _cmd: Dictionary = {}
var _elapsed := 0
var _total := 0
var _thumbs: Array[Image] = []
var _finger := Vector2.ZERO
var _from := Vector2.ZERO
var _down := false
var _menu_was_open := false
var _events: Array = []
var _shot := 0


func _initialize() -> void:
	var port := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			port = int(arg.trim_prefix("--port="))
		elif arg.begins_with("--dir="):
			_dir = arg.trim_prefix("--dir=")
	_peer.connect_to_host("127.0.0.1", port)


func _process(_delta: float) -> bool:
	_frame += 1
	if not _ready_done:
		_ready_done = true
		_connect_events()
		change_scene_to_file("res://src/game/menu/main_menu.tscn")
		return false
	if _frame < 30:
		return false
	if _cmd.is_empty():
		_cmd = _next_command()
		if _cmd.is_empty():
			quit()
			return true
		_begin()
	_undo_stray_pause()
	_advance()
	_elapsed += 1
	if _elapsed > _total:
		_reply()
	return false


func _next_command() -> Dictionary:
	while true:
		_peer.poll()
		var status := _peer.get_status()
		if status == StreamPeerTCP.STATUS_ERROR or status == StreamPeerTCP.STATUS_NONE:
			return {}
		if status == StreamPeerTCP.STATUS_CONNECTED and _peer.get_available_bytes() >= 4:
			return JSON.parse_string(_peer.get_utf8_string())
		OS.delay_msec(4)
	return {}


func _begin() -> void:
	_elapsed = 0
	_thumbs.clear()
	_events.clear()
	_from = _finger
	_total = maxi(2, roundi(float(_cmd.get("seconds", 0.0)) * 60.0))
	var at := Vector2(float(_cmd.get("x", 0.0)), float(_cmd.get("y", 0.0)))
	match str(_cmd.op):
		"tap":
			if _down:
				_touch(false, _finger)
			_total = 30
			_touch(true, at)
		"drag":
			if not _down:
				_from = at
				_touch(true, at)
		"lift":
			if _down:
				_touch(false, _finger)


func _advance() -> void:
	if _cmd.op == "tap" and _elapsed == 6:
		_touch(false, _finger)
	if _cmd.op == "drag" and _down:
		var at := Vector2(float(_cmd.x), float(_cmd.y))
		var ev := InputEventScreenDrag.new()
		ev.position = _from.lerp(at, clampf(float(_elapsed) / float(_total), 0.0, 1.0))
		ev.relative = ev.position - _finger
		_finger = ev.position
		Input.parse_input_event(ev)
	if _total >= 18 and _thumbs.size() < 4 and _elapsed == roundi(float(_total) * _thumbs.size() / 4.0) + 1:
		var image := root.get_texture().get_image()
		image.resize(THUMB.x, THUMB.y, Image.INTERPOLATE_LANCZOS)
		image.convert(Image.FORMAT_RGB8)
		_thumbs.append(image)


## The game pauses when its window loses focus, which is the desktop's doing and not the player's.
## Only a tap can open the pause menu on purpose.
func _undo_stray_pause() -> void:
	var menu: Variant = current_scene.get("_pause_menu") if current_scene != null else null
	if menu == null or _cmd.op == "tap":
		_menu_was_open = menu != null and menu.is_open()
		return
	if menu.is_open() and not _menu_was_open:
		_events.append([_frame, "stray_pause"])
		menu.resume()
		if _down:
			_touch(true, _finger)  # pausing made the game forget the finger


func _touch(pressed: bool, at: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.position = at
	ev.pressed = pressed
	_finger = at
	_down = pressed
	Input.parse_input_event(ev)


func _reply() -> void:
	_shot += 1
	var files: Array = []
	if _thumbs.size() == 4:
		var strip := Image.create_empty(THUMB.x * 4, THUMB.y, false, Image.FORMAT_RGB8)
		for i in 4:
			strip.blit_rect(_thumbs[i], Rect2i(Vector2i.ZERO, THUMB), Vector2i(THUMB.x * i, 0))
		files.append("%s/%03d_strip.jpg" % [_dir, _shot])
		strip.save_jpg(files[0], 0.85)
	var image := root.get_texture().get_image()
	files.append("%s/%03d.jpg" % [_dir, _shot])
	image.convert(Image.FORMAT_RGB8)
	image.save_jpg(files[-1], 0.9)
	var line := JSON.stringify({files = files, finger = _down, log = _state()}) + "\n"
	_peer.put_data(line.to_utf8_buffer())
	_cmd = {}


## What really happened. It is logged and never shown to the player.
func _state() -> Dictionary:
	var out := {frame = _frame, size = [root.size.x, root.size.y], events = _events.duplicate()}
	if current_scene == null:
		return out
	out.scene = current_scene.name
	var sim: Variant = current_scene.get("sim")
	if sim == null:
		return out
	out.paused = current_scene.get("_pause_menu").is_open()
	out.mode = current_scene.get("setup").mode
	out.score = Array(sim.score)
	out.holes = [_xy(sim.holes[0].position), _xy(sim.holes[1].position)]
	out.mass = [sim.holes[0].mass, sim.holes[1].mass]
	var director: Variant = current_scene.get("_director")
	var tracker: Variant = director.get("_tracker") if director != null else null
	if tracker != null:
		out.step = tracker.step_index
		out.card = director.get("_card").is_open()
	return out


func _xy(p: Vector2) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01)]


func _connect_events() -> void:
	var bus := root.get_node("Events")
	bus.connect("comet_swallowed", func(h: int) -> void: _events.append([_frame, "captured", h]))
	bus.connect("comet_spat", func(h: int) -> void: _events.append([_frame, "spat", h]))
	bus.connect("goal_scored", func(h: int) -> void: _events.append([_frame, "goal", h]))
	bus.connect("match_started", func() -> void: _events.append([_frame, "match_started"]))
	bus.connect("match_ended", func(h: int) -> void: _events.append([_frame, "match_ended", h]))
