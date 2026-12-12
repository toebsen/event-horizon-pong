extends TestCase
## Safe area: UI stays clear of notches and gesture bars, scaled from screen pixels to the canvas.


func test_notch_and_gesture_bar_become_canvas_insets() -> void:
	# 1080×2400 phone, 96 px notch strip on top, 48 px gesture bar, canvas stretched to 720×1600.
	var safe := Rect2i(0, 96, 1080, 2400 - 96 - 48)
	var insets := SafeArea.insets_for(safe, Rect2i(0, 0, 1080, 2400), Vector2(720, 1600))
	assert_almost(insets.y, 64.0, 0.001, "top clears the notch")
	assert_almost(insets.w, 32.0, 0.001, "bottom clears the gesture bar")
	assert_almost(insets.x, 0.0, 0.001, "no side inset")
	assert_almost(insets.z, 0.0, 0.001, "no side inset")


func test_landscape_cutout_on_the_side() -> void:
	var safe := Rect2i(80, 0, 2400 - 80, 1080)
	var insets := SafeArea.insets_for(safe, Rect2i(0, 0, 2400, 1080), Vector2(2400, 1080))
	assert_almost(insets.x, 80.0, 0.001, "left clears the cutout")
	assert_almost(insets.y, 0.0, 0.001)


func test_offset_window_measures_insets_from_its_own_edges() -> void:
	# Window placed at (0, 40) on a 1080×2440 screen; the notch ends at y = 136.
	var safe := Rect2i(0, 136, 1080, 2440 - 136)
	var insets := SafeArea.insets_for(safe, Rect2i(0, 40, 1080, 2400), Vector2(720, 1600))
	assert_almost(insets.y, 64.0, 0.001, "top inset counts from the window's top, not the screen's")
	assert_almost(insets.w, 0.0, 0.001, "window ends where the safe area ends")


func test_full_screen_safe_area_or_bad_input_gives_no_insets() -> void:
	var full := Rect2i(0, 0, 1080, 2400)
	assert_eq(SafeArea.insets_for(full, full, Vector2(720, 1600)), Vector4.ZERO, "no cutout")
	assert_eq(SafeArea.insets_for(full, Rect2i(), Vector2(720, 1600)), Vector4.ZERO, "no window yet")
	# A safe area larger than the window (e.g. desktop screen vs. a small window) never goes negative.
	var small_window := Rect2i(100, 100, 400, 700)
	var insets := SafeArea.insets_for(full, small_window, Vector2(400, 700))
	assert_eq(insets, Vector4.ZERO, "never negative")
