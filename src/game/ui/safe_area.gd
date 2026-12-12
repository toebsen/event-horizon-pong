class_name SafeArea
extends Control
## Full-screen Control that shrinks itself to the display's safe area on phones, so the
## notch, punch-hole camera, rounded corners and gesture bar never cover what's inside it.
## Desktop and web keep the full rect. Lets clicks through to whatever lies beneath.


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_fit)
	_fit()


## Insets (left, top, right, bottom) in canvas units: how far the safe area `safe` sits inside
## the window `window`, both in screen pixels, scaled to a canvas of `canvas_size`.
static func insets_for(safe: Rect2i, window: Rect2i, canvas_size: Vector2) -> Vector4:
	if window.size.x <= 0 or window.size.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return Vector4.ZERO
	var scale := canvas_size / Vector2(window.size)
	var left := maxi(0, safe.position.x - window.position.x)
	var top := maxi(0, safe.position.y - window.position.y)
	var right := maxi(0, window.end.x - safe.end.x)
	var bottom := maxi(0, window.end.y - safe.end.y)
	return Vector4(left * scale.x, top * scale.y, right * scale.x, bottom * scale.y)


func _fit() -> void:
	var insets := Vector4.ZERO
	if OS.has_feature("mobile"):
		var window := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		insets = insets_for(DisplayServer.get_display_safe_area(), window, get_viewport_rect().size)
	offset_left = insets.x
	offset_top = insets.y
	offset_right = -insets.z
	offset_bottom = -insets.w
