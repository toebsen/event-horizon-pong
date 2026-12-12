class_name BenchCase
extends RefCounted
## Base for bench files (tests/bench/bench_*.gd). Every method named `bench_<name>(b: Bencher)`
## builds its fixture, then calls `b.iter(func() -> void: ...)`.
## `before_all()` runs once per file, only if a bench in it is selected.


func before_all() -> void:
	pass
