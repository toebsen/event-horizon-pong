extends TestCase
## Synthesized audio: recipes render sane sounds and the drone follows mass.

const RATE := 22050
const CONFIG_PATH := "res://config/audio/default_audio.tres"

var _cfg: AudioConfig = load(CONFIG_PATH)


func _render(recipe: SfxRecipe, seed_value: int = 1) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return Synth.render_samples(recipe, RATE, rng)


func _peak(samples: PackedFloat32Array) -> float:
	var peak := 0.0
	for s in samples:
		peak = maxf(peak, absf(s))
	return peak


func _crossings(samples: PackedFloat32Array, from: int, to: int) -> int:
	var count := 0
	for i in range(from + 1, to):
		if (samples[i - 1] < 0.0) != (samples[i] < 0.0):
			count += 1
	return count


func _recipes() -> Array[SfxRecipe]:
	return [_cfg.drone, _cfg.chirp, _cfg.spit, _cfg.goal, _cfg.whoosh]


func test_every_recipe_is_audible_and_never_clips() -> void:
	for recipe in _recipes():
		var peak := _peak(_render(recipe))
		assert_gt(peak, 0.05, "audible")
		assert_true(peak <= 1.0, "no clipping")


func test_one_shots_match_duration_and_end_silent() -> void:
	for recipe in [_cfg.chirp, _cfg.spit, _cfg.goal, _cfg.whoosh]:
		var samples := _render(recipe)
		assert_eq(samples.size(), roundi(recipe.duration * RATE), "length")
		var tail := samples.slice(samples.size() - RATE / 500)  # last 2 ms
		assert_lt(_peak(tail), 0.05, "ends near silence")


func test_chirp_rises_and_spit_and_goal_fall() -> void:
	var rising := _render(_cfg.chirp)
	var half := rising.size() / 2
	assert_gt(_crossings(rising, half, rising.size()), _crossings(rising, 0, half), "chirp pitch rises")
	for recipe in [_cfg.spit, _cfg.goal]:
		var falling := _render(recipe)
		var mid := falling.size() / 2
		assert_lt(_crossings(falling, mid, falling.size()), _crossings(falling, 0, mid), "pitch falls")


func test_drone_loops_without_a_click_on_whole_cycles() -> void:
	var samples := _render(_cfg.drone)
	var step := 4.0 * _cfg.drone.freq_start / RATE  # largest sample-to-sample jump of the triangle
	assert_lt(absf(samples[0] - samples[samples.size() - 1]), step * 2.0 * _cfg.drone.gain, "no click")
	var cycles := float(samples.size()) * _cfg.drone.freq_start / RATE
	assert_almost(cycles, roundf(cycles), 0.01, "whole cycles")
	var stream := Synth.to_stream(samples, RATE, true)
	assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_eq(stream.loop_end, samples.size())


func test_drone_pitch_falls_as_mass_grows_and_holes_differ() -> void:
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


func test_rendering_is_deterministic_per_seed() -> void:
	assert_eq(_render(_cfg.whoosh, 7), _render(_cfg.whoosh, 7), "same seed, same samples")
	assert_true(_render(_cfg.whoosh, 7) != _render(_cfg.whoosh, 8), "different seed differs")
