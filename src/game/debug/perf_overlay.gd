class_name PerfOverlay
extends CanvasLayer
## In-game profiler: text rows plus a rolling per-physics-tick cost graph.
## Toggle with the `toggle_perf` action (F3) or a three-finger tap, in debug builds only (a
## player's three-finger touch in a release build must not open it). Read-only: it only
## looks at the PerfStats that the match fills in, and at engine monitors.

const TEXT_INTERVAL := 0.25
const NA := "n/a"

var stats: PerfStats

var _touches: Dictionary[int, bool] = {}
var _text_timer := 0.0

@onready var _panel: Control = %Panel
@onready var _label: Label = %Rows
@onready var _graph: PerfGraph = %Graph


func _ready() -> void:
	_panel.visible = false
	set_process(false)
	set_process_input(OS.is_debug_build())


func _exit_tree() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.TOGGLE_PERF):
		toggle()
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.canceled:
			_touches.clear()
		elif touch.pressed:
			_touches[touch.index] = true
			if _touches.size() == 3:
				toggle()
		else:
			_touches.erase(touch.index)


func _process(delta: float) -> void:
	_graph.queue_redraw()
	_text_timer -= delta
	if _text_timer <= 0.0:
		_text_timer = TEXT_INTERVAL
		_label.text = _rows()


func toggle() -> void:
	set_overlay_visible(not _panel.visible)


func set_overlay_visible(value: bool) -> void:
	_panel.visible = value
	set_process(value)
	_touches.clear()
	# Render-time measurement costs every frame, so it only runs while the overlay shows.
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), value)
	if value:
		_graph.stats = stats
		_text_timer = 0.0


func is_overlay_visible() -> bool:
	return _panel.visible


func _rows() -> String:
	var vp := get_viewport().get_viewport_rid()
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(vp)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(vp)
	var lines: PackedStringArray = [
		(
			"fps %d   frame %.1f ms   phys %.1f ms"
			% [
				Performance.get_monitor(Performance.TIME_FPS),
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			]
		),
		(
			"render cpu %s   gpu %s   draws %d"
			% [
				_ms_or_na(cpu),
				_ms_or_na(gpu),
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			]
		),
		"        last   avg   max",
	]
	if stats != null:
		for metric: StringName in [&"input", &"ai", &"sim"]:
			lines.append(
				(
					"%-6s %5.2f %5.2f %5.2f"
					% [metric, stats.last(metric), stats.avg(metric), stats.max_value(metric)]
				)
			)
	return "\n".join(lines)


func _ms_or_na(ms: float) -> String:
	return "%.1f ms" % ms if ms > 0.0 else NA
