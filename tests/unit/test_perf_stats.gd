extends TestCase
## PerfStats: rolling window statistics over the most recent samples.


func test_empty_metric_reads_zero() -> void:
	var s := PerfStats.new()
	assert_almost(s.last(&"ai"), 0.0)
	assert_almost(s.avg(&"ai"), 0.0)
	assert_almost(s.max_value(&"ai"), 0.0)


func test_last_avg_max_over_partial_window() -> void:
	var s := PerfStats.new()
	for ms: float in [1.0, 5.0, 3.0]:
		s.record(&"ai", ms)
	assert_almost(s.last(&"ai"), 3.0)
	assert_almost(s.avg(&"ai"), 3.0)
	assert_almost(s.max_value(&"ai"), 5.0)


func test_old_samples_fall_out_of_window() -> void:
	var s := PerfStats.new()
	s.record(&"ai", 99.0)
	for _i in PerfStats.WINDOW:
		s.record(&"ai", 1.0)
	assert_almost(s.max_value(&"ai"), 1.0, 0.0001, "spike aged out")
	assert_eq(s.count(&"ai"), PerfStats.WINDOW)


func test_metrics_are_independent() -> void:
	var s := PerfStats.new()
	s.record(&"ai", 4.0)
	s.record(&"sim", 0.5)
	assert_almost(s.last(&"ai"), 4.0)
	assert_almost(s.last(&"sim"), 0.5)
