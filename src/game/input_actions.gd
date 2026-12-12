class_name InputActions
extends RefCounted
## Registers default input actions at startup so they live in reviewable code
## instead of hand-edited project.godot blobs. Actions already defined in the
## Project Settings are left untouched (players/devs can rebind there).

const MOVE_LEFT := &"move_left"
const MOVE_RIGHT := &"move_right"
const MOVE_UP := &"move_up"
const MOVE_DOWN := &"move_down"
const SPIT := &"spit"
const PAUSE := &"pause"
const TOGGLE_PERF := &"toggle_perf"

const DEFAULT_KEYS := {
	MOVE_LEFT: [KEY_A, KEY_LEFT],
	MOVE_RIGHT: [KEY_D, KEY_RIGHT],
	MOVE_UP: [KEY_W, KEY_UP],
	MOVE_DOWN: [KEY_S, KEY_DOWN],
	SPIT: [KEY_SPACE],
	PAUSE: [KEY_ESCAPE, KEY_P],
	TOGGLE_PERF: [KEY_F3],
}


static func ensure_registered() -> void:
	for action: StringName in DEFAULT_KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for keycode: int in DEFAULT_KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = keycode as Key
			InputMap.action_add_event(action, ev)
