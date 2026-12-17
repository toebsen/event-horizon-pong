extends TestCase
## Game audio: every sound is wired up, loops loop and one-shots don't, and the hum follows mass.

const CONFIG_PATH := "res://config/audio/default_audio.tres"
const MENU_MUSIC_SCRIPT := preload("res://src/autoload/menu_music.gd")

var _cfg: AudioConfig = load(CONFIG_PATH)


func _loops(stream: AudioStream) -> bool:
	var ogg := stream as AudioStreamOggVorbis
	return ogg != null and ogg.loop


func test_every_sound_is_assigned_and_has_length() -> void:
	for stream in [_cfg.music, _cfg.menu_theme, _cfg.hole_hum, _cfg.chirp, _cfg.spit, _cfg.goal, _cfg.whoosh]:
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


func test_loops_loop_and_one_shots_end() -> void:
	assert_true(_loops(_cfg.music), "music loops")
	assert_true(_loops(_cfg.menu_theme), "menu theme loops")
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


func _menu_music() -> Node:
	var node := MENU_MUSIC_SCRIPT.new() as Node
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	return node


func test_menu_music_is_one_player_that_play_does_not_restart() -> void:
	var music := _menu_music()
	var player := music.get_child(0) as AudioStreamPlayer
	assert_false(player.playing, "silent until a menu asks")
	music.call("play")
	music.call("play")
	assert_eq(music.get_child_count(), 1, "one player however often it is asked")
	assert_true(player.playing, "playing")
	assert_eq(player.stream, _cfg.menu_theme, "plays the menu theme")
	assert_almost(player.volume_db, _cfg.menu_theme_volume_db, 0.001, "at the configured level")
	music.queue_free()


func test_menu_music_play_cancels_a_fade() -> void:
	var music := _menu_music()
	var player := music.get_child(0) as AudioStreamPlayer
	music.call("play")
	music.call("fade_out", 10.0)
	assert_true(player.playing, "still audible while it fades")
	music.call("play")
	assert_almost(player.volume_db, _cfg.menu_theme_volume_db, 0.001, "volume restored")
	assert_true(player.playing, "still playing")
	music.queue_free()


func test_menu_music_fade_out_while_silent_does_nothing() -> void:
	var music := _menu_music()
	music.call("fade_out", 1.0)
	assert_false((music.get_child(0) as AudioStreamPlayer).playing, "stays silent")
	music.queue_free()
