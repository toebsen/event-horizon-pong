extends SceneTree
## Headless test runner.
##   godot --headless --path . --import          # once, builds the class cache
##   godot --headless --path . -s res://tests/run_tests.gd [-- --filter=name]
## Exit code 0 = all passed, 1 = failures.

const TEST_DIR := "res://tests/unit"
const SETTLE_SEC := 0.5


## Collects script errors (not push_error/push_warning, which tests raise on purpose) so a test
## that crashes mid-way fails instead of reporting ok. The engine may log from other threads,
## hence the mutex.
class ScriptErrorLogger:
	extends Logger

	var _mutex := Mutex.new()
	var _errors := PackedStringArray()

	func _log_error(
		function: String,
		file: String,
		line: int,
		code: String,
		rationale: String,
		_editor_notify: bool,
		error_type: int,
		_script_backtraces: Array[ScriptBacktrace]
	) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		_mutex.lock()
		_errors.append(
			(
				"SCRIPT ERROR: %s at %s:%d (%s)"
				% [code if rationale.is_empty() else rationale, file, line, function]
			)
		)
		_mutex.unlock()

	## Returns the errors seen since the last call and forgets them.
	func take() -> PackedStringArray:
		_mutex.lock()
		var out := _errors
		_errors = PackedStringArray()
		_mutex.unlock()
		return out


func _initialize() -> void:
	# Deferred so the root viewport is inside the tree: tests may add nodes to it.
	_run_all.call_deferred()


func _run_all() -> void:
	var filter := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--filter="):
			filter = arg.trim_prefix("--filter=")

	var errors := ScriptErrorLogger.new()
	OS.add_logger(errors)
	var passed := 0
	var failed := 0
	var started := Time.get_ticks_msec()
	for file in _test_files():
		var script := load(TEST_DIR.path_join(file)) as GDScript
		# A script with a parse error still loads; it just can't be instantiated.
		if script == null or not script.can_instantiate():
			printerr("[LOAD ERROR] ", file)
			failed += 1
			continue
		for method in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			if filter != "" and not (file + ":" + method_name).contains(filter):
				continue
			var test: TestCase = script.new()
			test.before_each()
			errors.take()
			test.call(method_name)
			test.failures.append_array(errors.take())
			if test.failures.is_empty():
				passed += 1
				print("  ok   %s:%s" % [file, method_name])
			else:
				failed += 1
				print("  FAIL %s:%s" % [file, method_name])
				for f in test.failures:
					print("       - ", f)

	print("\n%d passed, %d failed (%d ms)" % [passed, failed, Time.get_ticks_msec() - started])
	# Tests that free a match scene leave stopped audio playbacks that the audio server releases
	# only on a later step of its mix thread (see tests/smoke/smoke.gd). Quitting at once would
	# report them as leaked, so let the engine settle first.
	await create_timer(SETTLE_SEC).timeout
	quit(1 if failed > 0 or passed == 0 else 0)


func _test_files() -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(TEST_DIR):
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(f)
	out.sort()
	return out
