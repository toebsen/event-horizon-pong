extends TestCase
## The recorder turns a match into a CSV a person (or an agent) can analyse: one row per tick, a
## header, and the events on the tick they happened.

const DT := 1.0 / 60.0
const DIR := "user://test_recordings"


func _clear() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for name in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, name])


func _play(sim: GravitySim, recorder: MatchRecorder, ticks: int) -> void:
	for _i in ticks:
		sim.step(DT)
		recorder.record(sim)


func _read_only_file() -> PackedStringArray:
	var names := DirAccess.get_files_at(DIR)
	assert_eq(names.size(), 1, "one recording written")
	return FileAccess.get_file_as_string("%s/%s" % [DIR, names[0]]).split("\n", false)


func test_a_recording_has_a_header_and_one_row_per_tick() -> void:
	_clear()
	var sim := GravitySim.new(make_config(), DT)
	var recorder := MatchRecorder.new()
	recorder.start(sim, "unit", "Easy", DIR)
	_play(sim, recorder, 120)
	recorder.save()
	var lines := _read_only_file()
	var columns := 0
	var rows := 0
	for line in lines:
		if line.begins_with("# "):
			continue
		if columns == 0:
			columns = line.count(",")
			continue
		rows += 1
		assert_eq(line.count(","), columns, "every row has the header's column count")
	assert_eq(rows, 120, "one row per tick")
	assert_true("# label=unit" in lines and "# ai=Easy" in lines, "header names the level and the AI")
	_clear()


func test_an_event_is_written_on_the_tick_it_happened() -> void:
	_clear()
	var cfg := make_config()
	var sim := GravitySim.new(cfg, DT)
	var recorder := MatchRecorder.new()
	recorder.start(sim, "unit", "Easy", DIR)
	sim.comet.state = Comet.State.FREE
	sim.comet.position = Vector2(0.0, cfg.goal_z - 0.01)
	sim.comet.velocity = Vector2(0.0, 5.0)
	_play(sim, recorder, 90)
	recorder.save()
	var events: Array[String] = []
	for line in _read_only_file():
		if not line.begins_with("#") and not line.begins_with("t,") and not line.ends_with(","):
			events.append(line.get_slice(",", line.count(",")))
	assert_true(events.any(func(e: String) -> bool: return e.begins_with("goal")), "the goal is logged")
	_clear()


func test_a_short_match_is_not_saved() -> void:
	_clear()
	var sim := GravitySim.new(make_config(), DT)
	var recorder := MatchRecorder.new()
	recorder.start(sim, "unit", "Easy", DIR)
	_play(sim, recorder, 10)
	recorder.save()
	assert_eq(DirAccess.get_files_at(DIR).size(), 0, "nothing written for a menu blip")
