class_name TestCase
extends RefCounted
## Minimal assertion base for headless tests (no addon needed).
## Every method whose name starts with `test_` is run by tests/run_tests.gd.

var failures: PackedStringArray = PackedStringArray()


func before_each() -> void:
	pass


func assert_true(cond: bool, msg: String = "") -> void:
	if not cond:
		failures.append("expected true. " + msg)


func assert_false(cond: bool, msg: String = "") -> void:
	if cond:
		failures.append("expected false. " + msg)


func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if actual != expected:
		failures.append("expected %s, got %s. %s" % [str(expected), str(actual), msg])


func assert_almost(actual: float, expected: float, tolerance: float = 0.001, msg: String = "") -> void:
	if absf(actual - expected) > tolerance:
		failures.append("expected %f ± %f, got %f. %s" % [expected, tolerance, actual, msg])


func assert_gt(actual: float, bound: float, msg: String = "") -> void:
	if not actual > bound:
		failures.append("expected > %f, got %f. %s" % [bound, actual, msg])


func assert_lt(actual: float, bound: float, msg: String = "") -> void:
	if not actual < bound:
		failures.append("expected < %f, got %f. %s" % [bound, actual, msg])


## Fresh deterministic config for tests.
func make_config() -> SimConfig:
	var cfg := SimConfig.new()
	cfg.rng_seed = 1234
	return cfg
