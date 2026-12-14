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
## Local versus: the bottom player (hole 0) uses the arrows and Enter, the top player
## (hole 1) WASD and Space.
const P1_LEFT := &"p1_left"
const P1_RIGHT := &"p1_right"
const P1_UP := &"p1_up"
const P1_DOWN := &"p1_down"
const P1_SPIT := &"p1_spit"
const P2_LEFT := &"p2_left"
const P2_RIGHT := &"p2_right"
const P2_UP := &"p2_up"
const P2_DOWN := &"p2_down"
const P2_SPIT := &"p2_spit"
const PAUSE := &"pause"
const TOGGLE_PERF := &"toggle_perf"

const DEFAULT_KEYS := {
	MOVE_LEFT: [KEY_A, KEY_LEFT],
	MOVE_RIGHT: [KEY_D, KEY_RIGHT],
	MOVE_UP: [KEY_W, KEY_UP],
	MOVE_DOWN: [KEY_S, KEY_DOWN],
	SPIT: [KEY_SPACE],
	P1_LEFT: [KEY_LEFT],
	P1_RIGHT: [KEY_RIGHT],
	P1_UP: [KEY_UP],
	P1_DOWN: [KEY_DOWN],
	P1_SPIT: [KEY_ENTER, KEY_KP_ENTER],
	P2_LEFT: [KEY_A],
	P2_RIGHT: [KEY_D],
	P2_UP: [KEY_W],
	P2_DOWN: [KEY_S],
	P2_SPIT: [KEY_SPACE],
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
