extends SceneTree
## Headless bench runner. Prints one `BENCH {json}` line per bench; tools/dev.py does the statistics.
##   godot --headless --path . -s res://tests/bench/run_bench.gd -- [--filter=name] [--samples=N]
## Bench files are tests/bench/bench_*.gd; each `bench_<name>(b: Bencher)` method is one bench.

const BENCH_DIR := "res://tests/bench"


func _initialize() -> void:
	var filter := ""
	var samples := 50
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--filter="):
			filter = arg.trim_prefix("--filter=")
		elif arg.begins_with("--samples="):
			samples = int(arg.trim_prefix("--samples="))

	for file in _bench_files():
		var script := load(BENCH_DIR.path_join(file)) as GDScript
		if script == null:
			printerr("[LOAD ERROR] ", file)
			quit(2)
			return
		var case_name := file.get_basename().trim_prefix("bench_")
		var case: BenchCase = null
		for method in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("bench_"):
				continue
			var bench_name := case_name + ":" + method_name.trim_prefix("bench_")
			if filter != "" and not bench_name.contains(filter):
				continue
			if case == null:
				case = script.new()
				case.before_all()
			var b := Bencher.new()
			b.sample_count = samples
			case.call(method_name, b)
			print(
				(
					"BENCH "
					+ (
						JSON
						. stringify(
							{
								"name": bench_name,
								"note": b.note,
								"samples_ns": Array(b.samples_ns),
								"iters": b.iters,
							}
						)
					)
				)
			)
	quit(0)


func _bench_files() -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(BENCH_DIR):
		if f.begins_with("bench_") and f.ends_with(".gd"):
			out.append(f)
	out.sort()
	return out
