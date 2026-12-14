extends TestCase
## Player input: lifting a finger spits, but only a finger the match saw go down. A tap on the
## pause menu's Resume button must not launch a held comet when the game continues.


func _touch(index: int, pressed: bool) -> InputEventScreenTouch:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = pressed
	return touch


## A control inside the tree (it measures touches against the viewport), freed by the test.
func _control_in_tree() -> PlayerControl:
	var control := PlayerControl.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(control)
	return control


func _spits(control: PlayerControl) -> bool:
	return control.get("_spit_requested")


func test_lifting_a_finger_spits() -> void:
	var control := _control_in_tree()
	control._unhandled_input(_touch(0, true))
	assert_false(_spits(control), "touching down does not spit")
	control._unhandled_input(_touch(0, false))
	assert_true(_spits(control), "lifting the finger spits")
	control.free()


func test_lift_without_a_seen_touch_down_does_not_spit() -> void:
	var control := _control_in_tree()
	control._unhandled_input(_touch(0, false))
	assert_false(_spits(control), "Resume's lift arrives without its touch-down")
	control.free()


func test_pausing_forgets_fingers_that_were_down() -> void:
	var control := _control_in_tree()
	control._unhandled_input(_touch(0, true))
	control.notification(Node.NOTIFICATION_PAUSED)
	control._unhandled_input(_touch(0, false))
	assert_false(_spits(control), "a finger held through a pause does not spit on lift")
	control.free()


func _target_offset(hole_index: int, left_handed: bool) -> Vector2:
	var tree := Engine.get_main_loop() as SceneTree
	var camera := FieldCamera.new()
	tree.root.add_child(camera)
	var control := _control_in_tree()
	control.camera = camera
	control.hole_index = hole_index
	control.left_handed = left_handed
	var pos := tree.root.get_visible_rect().size * 0.5
	var touch := _touch(0, true)
	touch.position = pos
	control._unhandled_input(touch)
	var target: Vector2 = control.get("_pointer_target")
	var offset := target - camera.screen_to_field(pos, Vector2.ZERO)
	control.free()
	camera.free()
	return offset


func test_hole_sits_ahead_of_the_finger_and_away_from_the_thumb() -> void:
	var right := _target_offset(GravitySim.PLAYER, false)
	var left := _target_offset(GravitySim.PLAYER, true)
	assert_lt(right.y, 0.0, "above the finger, toward the opponent")
	assert_lt(right.x, 0.0, "right-handed: left of the finger")
	assert_gt(left.x, 0.0, "left-handed: right of the finger")
	assert_almost(left.x, -right.x, 0.0001, "mirror images")
	assert_almost(left.y, right.y, 0.0001, "same height")


func test_top_player_is_the_bottom_player_turned_around() -> void:
	var bottom := _target_offset(GravitySim.PLAYER, false)
	var top := _target_offset(GravitySim.OPPONENT, false)
	assert_gt(top.y, 0.0, "ahead of the top player's finger is toward the bottom")
	assert_almost(top.x, -bottom.x, 0.0001, "left of their finger is screen right")
	assert_almost(top.y, -bottom.y, 0.0001)


func _region_touch(control: PlayerControl, index: int, fraction_y: float, pressed: bool) -> void:
	var size := (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size
	var touch := _touch(index, pressed)
	touch.position = Vector2(size.x * 0.5, size.y * fraction_y)
	control._unhandled_input(touch)


func test_a_touch_outside_the_region_neither_steers_nor_spits() -> void:
	var top := _control_in_tree()
	top.hole_index = GravitySim.OPPONENT
	top.touch_region = MatchSetup.TOP_HALF
	_region_touch(top, 0, 0.8, true)
	_region_touch(top, 0, 0.8, false)
	assert_false(_spits(top), "a finger in the other player's half is not ours")
	_region_touch(top, 1, 0.2, true)
	_region_touch(top, 1, 0.2, false)
	assert_true(_spits(top), "a finger in our half spits on lift")
	top.free()


func test_a_finger_claimed_by_one_half_is_ignored_by_the_other() -> void:
	var bottom := _control_in_tree()
	bottom.touch_region = MatchSetup.BOTTOM_HALF
	var top := _control_in_tree()
	top.hole_index = GravitySim.OPPONENT
	top.touch_region = MatchSetup.TOP_HALF
	for control in [bottom, top]:
		_region_touch(control, 0, 0.75, true)
		_region_touch(control, 0, 0.75, false)
	assert_true(_spits(bottom), "bottom player's finger")
	assert_false(_spits(top), "top player unaffected")
	bottom.free()
	top.free()


## Hole target after one finger goes down at `down` and drags to `drag_to` (screen fractions).
func _steered_target(region: Rect2, down: Vector2, drag_to: Vector2, drag_index: int = 0) -> Vector2:
	var tree := Engine.get_main_loop() as SceneTree
	var size := tree.root.get_visible_rect().size
	var camera := FieldCamera.new()
	tree.root.add_child(camera)
	var control := _control_in_tree()
	control.camera = camera
	control.touch_region = region
	var touch := _touch(0, true)
	touch.position = size * down
	control._unhandled_input(touch)
	var drag := InputEventScreenDrag.new()
	drag.index = drag_index
	drag.position = size * drag_to
	control._unhandled_input(drag)
	var sim := GravitySim.new(make_config())
	var before: Vector2 = sim.holes[GravitySim.PLAYER].target
	control.apply(sim)
	var target: Vector2 = sim.holes[GravitySim.PLAYER].target
	control.free()
	camera.free()
	return target - before


func test_touch_and_drag_steer_the_hole() -> void:
	var moved := _steered_target(Rect2(0.0, 0.0, 1.0, 1.0), Vector2(0.5, 0.8), Vector2(0.8, 0.8))
	assert_gt(moved.x, 0.5, "the hole heads to where the finger (or mouse) dragged")


func test_drags_of_unclaimed_fingers_do_not_move_the_target() -> void:
	# Finger 0 goes down in the top half, outside our region; finger 3 was never seen going down.
	var moved := _steered_target(MatchSetup.BOTTOM_HALF, Vector2(0.5, 0.2), Vector2(0.9, 0.8), 3)
	assert_eq(moved, Vector2.ZERO, "no claimed finger, so the target stays put")
