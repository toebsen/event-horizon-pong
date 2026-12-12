class_name PerfStats
extends RefCounted
## Named rolling windows of millisecond samples (one ring per metric).
## Fed by the match loop, read by the perf overlay and the editor's custom monitors.

const WINDOW := 120

var _rings: Dictionary[StringName, PackedFloat32Array] = {}
var _heads: Dictionary[StringName, int] = {}
var _counts: Dictionary[StringName, int] = {}


func record(metric: StringName, ms: float) -> void:
	if not _rings.has(metric):
		var ring := PackedFloat32Array()
		ring.resize(WINDOW)
		_rings[metric] = ring
		_heads[metric] = 0
		_counts[metric] = 0
	var head: int = _heads[metric]
	_rings[metric][head] = ms
	_heads[metric] = (head + 1) % WINDOW
	_counts[metric] = mini(_counts[metric] + 1, WINDOW)


func count(metric: StringName) -> int:
	return _counts.get(metric, 0)


## Most recent sample, 0 if none.
func last(metric: StringName) -> float:
	return sample(metric, 0)


func avg(metric: StringName) -> float:
	var n := count(metric)
	if n == 0:
		return 0.0
	var total := 0.0
	for i in n:
		total += sample(metric, i)
	return total / float(n)


func max_value(metric: StringName) -> float:
	var peak := 0.0
	for i in count(metric):
		peak = maxf(peak, sample(metric, i))
	return peak


## Sample `age` records ago (0 = newest); 0 when out of range.
func sample(metric: StringName, age: int) -> float:
	if age < 0 or age >= count(metric):
		return 0.0
	var ring: PackedFloat32Array = _rings[metric]
	return ring[posmod(_heads[metric] - 1 - age, WINDOW)]
