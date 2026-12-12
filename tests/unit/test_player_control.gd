extends TestCase
## Player input: lifting a finger spits, but only a finger the match saw go down. A tap on the
## pause menu's Resume button must not launch a held comet when the game continues.


func _touch(index: int, pressed: bool) -> InputEventScreenTouch:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = pressed
	return touch


func _spits(control: PlayerControl) -> bool:
	return control.get("_spit_requested")


func test_lifting_a_finger_spits() -> void:
	var control := PlayerControl.new()
	control._unhandled_input(_touch(0, true))
	assert_false(_spits(control), "touching down does not spit")
	control._unhandled_input(_touch(0, false))
	assert_true(_spits(control), "lifting the finger spits")
	control.free()


func test_lift_without_a_seen_touch_down_does_not_spit() -> void:
	var control := PlayerControl.new()
	control._unhandled_input(_touch(0, false))
	assert_false(_spits(control), "Resume's lift arrives without its touch-down")
	control.free()


func test_pausing_forgets_fingers_that_were_down() -> void:
	var control := PlayerControl.new()
	control._unhandled_input(_touch(0, true))
	control.notification(Node.NOTIFICATION_PAUSED)
	control._unhandled_input(_touch(0, false))
	assert_false(_spits(control), "a finger held through a pause does not spit on lift")
	control.free()
