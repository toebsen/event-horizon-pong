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


## Field position the hole is steered to when a finger touches `screen_pos`.
func _target_for_touch(left_handed: bool, screen_pos: Vector2) -> Vector2:
	var tree := Engine.get_main_loop() as SceneTree
	var camera := FieldCamera.new()
	tree.root.add_child(camera)
	var control := PlayerControl.new()
	control.camera = camera
	control.left_handed = left_handed
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = screen_pos
	control._unhandled_input(touch)
	var target: Vector2 = control.get("_pointer_target")
	var finger := camera.screen_to_field(screen_pos, Vector2.ZERO)
	control.free()
	camera.free()
	return target - finger


func test_hole_sits_above_the_finger_and_away_from_the_thumb() -> void:
	var viewport_size := (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size
	var pos := viewport_size * 0.5
	var right := _target_for_touch(false, pos)
	var left := _target_for_touch(true, pos)
	assert_lt(right.y, 0.0, "above the finger, toward the opponent")
	assert_lt(right.x, 0.0, "right-handed: left of the finger")
	assert_gt(left.x, 0.0, "left-handed: right of the finger")
	assert_almost(left.x, -right.x, 0.0001, "mirror images")
	assert_almost(left.y, right.y, 0.0001, "same height")
