class_name PerfGraph
extends Control
## Bar graph of per-physics-tick cost (input + ai + sim, ai stacked in its own colour)
## with a line at the 60 Hz frame budget. Read-only view of a PerfStats.

const BUDGET_MS := 1000.0 / 60.0
const SCALE_MS := BUDGET_MS * 1.5
const COLOR_OTHER := Color(0.35, 0.8, 1.0, 0.9)
const COLOR_AI := Color(1.0, 0.55, 0.2, 0.95)
const COLOR_BUDGET := Color(1.0, 0.25, 0.25, 0.9)

var stats: PerfStats


func _draw() -> void:
	if stats == null:
		return
	var n := PerfStats.WINDOW
	var bar_w := size.x / float(n)
	for age in stats.count(&"sim"):
		var ai := stats.sample(&"ai", age)
		var other := stats.sample(&"sim", age) + stats.sample(&"input", age)
		var ai_h := minf(ai / SCALE_MS, 1.0) * size.y
		var other_h := minf((ai + other) / SCALE_MS, 1.0) * size.y - ai_h
		var x := size.x - float(age + 1) * bar_w
		draw_rect(Rect2(x, size.y - ai_h, bar_w, ai_h), COLOR_AI)
		draw_rect(Rect2(x, size.y - ai_h - other_h, bar_w, other_h), COLOR_OTHER)
	var y := size.y - BUDGET_MS / SCALE_MS * size.y
	draw_line(Vector2(0.0, y), Vector2(size.x, y), COLOR_BUDGET, 1.0)
