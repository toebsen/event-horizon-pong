extends TestCase
## Game audio: every sound is wired up, beds loop and one-shots don't, and the hum follows mass.

const CONFIG_PATH := "res://config/audio/default_audio.tres"

var _cfg: AudioConfig = load(CONFIG_PATH)


func _loops(stream: AudioStream) -> bool:
	var ogg := stream as AudioStreamOggVorbis
	return ogg != null and ogg.loop


func test_every_sound_is_assigned_and_has_length() -> void:
	for stream in [_cfg.organ_bed, _cfg.hole_hum, _cfg.chirp, _cfg.spit, _cfg.goal, _cfg.whoosh]:
		assert_true(stream != null, "stream assigned")
		if stream == null:
			continue
		assert_gt(stream.get_length(), 0.1, "stream has audio")


func test_every_sound_file_is_rendered_by_the_sounds_script() -> void:
	# AGENTS.md: all audio comes from tools/sounds.py (pedalboard), never from elsewhere.
	var script := FileAccess.get_file_as_string("res://tools/sounds.py")
	assert_gt(script.length(), 0, "tools/sounds.py readable")
	var files := DirAccess.get_files_at("res://assets/audio")
	for file in files:
		if file.get_extension() != "ogg":
			continue
		var call := 'save("%s"' % file.get_basename()
		assert_true(call in script, "%s is rendered by tools/sounds.py" % file)


func test_beds_loop_and_one_shots_end() -> void:
	assert_true(_loops(_cfg.organ_bed), "organ bed loops")
	assert_true(_loops(_cfg.hole_hum), "hole hum loops")
	for stream in [_cfg.chirp, _cfg.spit, _cfg.goal, _cfg.whoosh]:
		assert_false(_loops(stream), "one-shot ends")


func test_hum_pitch_falls_as_mass_grows_and_holes_differ() -> void:
	var sim_cfg := make_config()
	var last := INF
	for mass in [sim_cfg.base_mass, 60.0, 80.0, sim_cfg.max_mass]:
		var pitch := GameAudio.drone_pitch(1.0, mass, sim_cfg.base_mass, _cfg.drone_mass_exponent)
		assert_lt(pitch, last, "heavier hole rings lower")
		last = pitch
	assert_almost(GameAudio.drone_pitch(1.0, 40.0, 40.0, 0.5), 1.0, 0.0001, "base mass is unscaled")
	var player := GameAudio.drone_pitch(_cfg.player_drone_pitch, 40.0, 40.0, _cfg.drone_mass_exponent)
	var opponent := GameAudio.drone_pitch(_cfg.opponent_drone_pitch, 40.0, 40.0, _cfg.drone_mass_exponent)
	assert_true(absf(player - opponent) > 0.1, "holes are distinguishable")
