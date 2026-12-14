class_name StarRow
extends Control
## A row of five-point stars, drawn: filled where the goal is met, an outline where it is not.
## Level select and the result panel show goals with it, so there is one place that turns a
## goal bitmask (bit i = goal i, as `LevelDef.stars_earned`) into stars. Drawn rather than typed
## as ★ and ☆ because the default font has no such glyphs on every platform (e.g. web).

const FILLED_COLOR := Color("ffd24d")
const EMPTY_COLOR := Color("8a8fa3")
## Radius of the inner points, as a fraction of the outer ones.
const INNER_RATIO := 0.4
## Space between stars, as a fraction of the star's width.
const GAP := 0.3
const OUTLINE_WIDTH := 2.0

## Height and width of one star, in pixels.
@export var star_size: float = 28.0:
	set(value):
		star_size = value
		_update_size()
@export var filled_color: Color = FILLED_COLOR:
	set(value):
		filled_color = value
		queue_redraw()
@export var empty_color: Color = EMPTY_COLOR:
	set(value):
		empty_color = value
		queue_redraw()

var _count: int = 0
var _mask: int = 0
var _first: int = 0


## True if goal `index` is set in `mask`.
static func is_lit(mask: int, index: int) -> bool:
	return mask & (1 << index) != 0


## The ten corners of a star of outer radius `radius` around `center`, one point up.
static func star_points(center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		var r := radius if i % 2 == 0 else radius * INNER_RATIO
		var angle := -PI / 2.0 + float(i) * PI / 5.0
		points.append(center + Vector2(cos(angle), sin(angle)) * r)
	return points


## Shows `count` stars, lit as goals `first`, `first + 1`, … of `mask`.
func configure(count: int, mask: int, first: int = 0) -> void:
	_count = count
	_mask = mask
	_first = first
	_update_size()
	queue_redraw()


## How many stars are filled.
func lit_count() -> int:
	var lit := 0
	for i in _count:
		if is_lit(_mask, _first + i):
			lit += 1
	return lit


func _draw() -> void:
	var radius := star_size / 2.0
	for i in _count:
		var center := Vector2(radius + float(i) * star_size * (1.0 + GAP), radius)
		var points := star_points(center, radius)
		if is_lit(_mask, _first + i):
			draw_colored_polygon(points, filled_color)
		else:
			points.append(points[0])
			draw_polyline(points, empty_color, OUTLINE_WIDTH, true)


func _update_size() -> void:
	var width := star_size * (float(_count) * (1.0 + GAP) - GAP) if _count > 0 else 0.0
	custom_minimum_size = Vector2(width, star_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
