class_name PlayerControl
extends Node
## Turns touch / mouse / keyboard input into a target for the player's hole
## and spit requests. Mouse is handled as touch (project setting
## input_devices/pointing/emulate_touch_from_mouse), so there is one code path.

## Where the hole sits relative to the finger (x, z), so the thumb doesn't cover it: above it,
## and slightly to its left for a right-handed player. Left-handed play mirrors x.
@export var touch_offset: Vector2 = Vector2(-0.5, -1.3)
@export var keyboard_reach: float = 2.0

var camera: FieldCamera
var hole_index: int = GravitySim.PLAYER
var left_handed: bool = false

var _has_pointer_target: bool = false
var _pointer_target: Vector2 = Vector2.ZERO
var _spit_requested: bool = false
## Fingers whose touch-down reached the match. Only their lift spits: a tap on Resume goes down
## while the tree is paused, so its lift (after unpausing) must not launch a held comet.
var _fingers_down: Dictionary[int, bool] = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_fingers_down.clear()
		_spit_requested = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_fingers_down[touch.index] = true
			_set_pointer(touch.position)
		elif _fingers_down.erase(touch.index):
			_spit_requested = true
	elif event is InputEventScreenDrag:
		_set_pointer((event as InputEventScreenDrag).position)


## Called once per physics tick, before the simulation steps.
func apply(sim: GravitySim) -> void:
	var hole: BlackHole = sim.holes[hole_index]
	var axis: Vector2 = Input.get_vector(
		InputActions.MOVE_LEFT, InputActions.MOVE_RIGHT, InputActions.MOVE_UP, InputActions.MOVE_DOWN
	)
	if axis != Vector2.ZERO:
		hole.target = hole.position + axis * keyboard_reach
		_has_pointer_target = false
	elif _has_pointer_target:
		hole.target = _pointer_target

	if _spit_requested or Input.is_action_just_pressed(InputActions.SPIT):
		sim.request_spit(hole_index, sim.velocity_aim(hole_index))
	_spit_requested = false


func _set_pointer(screen_pos: Vector2) -> void:
	if camera == null:
		return
	var p: Vector2 = camera.screen_to_field(screen_pos, _pointer_target)
	var offset := touch_offset
	if left_handed:
		offset.x = -offset.x
	_pointer_target = p + offset
	_has_pointer_target = true
