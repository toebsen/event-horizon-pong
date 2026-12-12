class_name Bencher
extends RefCounted
## Timing loop handed to every `bench_*` method (criterion-style).
## `iter()` warms up, picks an iteration count so one sample takes a few ms, then records
## `sample_count` samples of nanoseconds per iteration. Statistics live in tools/dev.py.

const WARMUP_USEC := 500_000
const TARGET_SAMPLE_USEC := 7_500

var sample_count: int = 50
## Free-form detail printed next to the bench name (e.g. "candidates=61").
var note: String = ""
## Nanoseconds per iteration, one entry per sample.
var samples_ns := PackedFloat64Array()
## Iterations inside each sample.
var iters: int = 0


## Times `routine`. Build fixtures before calling this; only the callable is measured.
func iter(routine: Callable) -> void:
	var batch := 1
	var warm_end := Time.get_ticks_usec() + WARMUP_USEC
	while Time.get_ticks_usec() < warm_end:
		var t0 := Time.get_ticks_usec()
		_run(routine, batch)
		var took := Time.get_ticks_usec() - t0
		if took < TARGET_SAMPLE_USEC:
			batch *= 2
	iters = batch
	samples_ns.clear()
	for _s in sample_count:
		var t0 := Time.get_ticks_usec()
		_run(routine, iters)
		samples_ns.append(float(Time.get_ticks_usec() - t0) * 1000.0 / float(iters))


func _run(routine: Callable, count: int) -> void:
	for _i in count:
		routine.call()
