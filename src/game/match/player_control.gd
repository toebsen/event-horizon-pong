class_name PlayerControl
extends Node
## Turns touch / mouse / keyboard input into a target for one human's hole and spit requests.
## Mouse is handled as touch (project setting input_devices/pointing/emulate_touch_from_mouse),
## so there is one code path. Each instance is configured, not subclassed: local versus runs
## two, each with its own hole, keys and share of the screen.

## Where the hole sits relative to the finger (x, z) for the bottom player, so the thumb
## doesn't cover it: ahead of the finger, and slightly to its left when right-handed. The top
## player faces the other way, so their offset is this one turned by 180 degrees. Left-handed
## play mirrors x.
@export var touch_offset: Vector2 = Vector2(-0.5, -1.3)
@export var keyboard_reach: float = 2.0
## Keys that drive this hole.
@export var actions: ControlActions = preload("res://config/controls/solo.tres")
## Part of the screen this control listens to, in 0..1 of the viewport: (x, y, width, height).
@export var touch_region: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)

var camera: FieldCamera
var hole_index: int = GravitySim.PLAYER
var left_handed: bool = false

var _has_pointer_target: bool = false
var _pointer_target: Vector2 = Vector2.ZERO
var _spit_requested: bool = false
## Fingers this control claimed: their touch-down landed in `touch_region` and reached the match.
## Only a claimed finger steers and, on lift, spits. A tap on Resume goes down while the tree is
## paused, so its lift (after unpausing) must not launch a held comet, and in versus a finger in
## the other player's half is not ours.
var _fingers_down: Dictionary[int, bool] = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_fingers_down.clear()
		_spit_requested = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _in_region(touch.position):
				_fingers_down[touch.index] = true
				_set_pointer(touch.position)
		elif _fingers_down.erase(touch.index):
			_spit_requested = true
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _fingers_down.has(drag.index):
			_set_pointer(drag.position)


## Called once per physics tick, before the simulation steps.
func apply(sim: GravitySim) -> void:
	var hole: BlackHole = sim.holes[hole_index]
	var axis: Vector2 = Input.get_vector(actions.left, actions.right, actions.up, actions.down)
	if axis != Vector2.ZERO:
		hole.target = hole.position + axis * keyboard_reach
		_has_pointer_target = false
	elif _has_pointer_target:
		hole.target = _pointer_target

	if _spit_requested or Input.is_action_just_pressed(actions.spit):
		sim.request_spit(hole_index, sim.velocity_aim(hole_index))
	_spit_requested = false


func _in_region(screen_pos: Vector2) -> bool:
	var size := get_viewport().get_visible_rect().size
	return touch_region.has_point(screen_pos / size)


func _set_pointer(screen_pos: Vector2) -> void:
	if camera == null:
		return
	var p: Vector2 = camera.screen_to_field(screen_pos, _pointer_target)
	# The bottom player attacks toward -z; the top player is the same picture turned around.
	var offset := touch_offset * float(-GravitySim.attack_dir(hole_index))
	if left_handed:
		offset.x = -offset.x
	_pointer_target = p + offset
	_has_pointer_target = true
