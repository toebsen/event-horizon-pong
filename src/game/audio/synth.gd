class_name Synth
extends RefCounted
## Offline sound synthesis: renders an `SfxRecipe` to samples and wraps them in an
## `AudioStreamWAV`. Pure functions; randomness comes from the caller's seeded RNG.

const MIN_CUTOFF_HZ := 20.0


## Renders `recipe` to mono samples in [-gain, gain].
static func render_samples(
	recipe: SfxRecipe, mix_rate: int, rng: RandomNumberGenerator
) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if recipe.loop:
		_render_loop(recipe, mix_rate, out)
	else:
		_render_oneshot(recipe, mix_rate, rng, out)
	_normalise(out, recipe.gain)
	return out


## Wraps samples in a 16-bit mono stream; `loop` loops the whole buffer.
static func to_stream(samples: PackedFloat32Array, mix_rate: int, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, roundi(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream


static func _render_loop(recipe: SfxRecipe, mix_rate: int, out: PackedFloat32Array) -> void:
	# Every component completes a whole number of cycles over the loop: no click at the seam.
	var frames := maxi(1, roundi(recipe.duration * mix_rate))
	var length := float(frames) / mix_rate
	var cycles := maxf(1.0, roundf(recipe.freq_start * length))
	var detune_cycles := roundf(recipe.detune_hz * length)
	out.resize(frames)
	for i in frames:
		var u := float(i) / frames
		var s := _partials(recipe.harmonics, cycles * u)
		if recipe.detune_hz != 0.0:
			s += _partials(recipe.harmonics, (cycles + detune_cycles) * u)
		var swell := 1.0 - recipe.swell_depth * (0.5 - 0.5 * cos(TAU * u))
		out[i] = s * swell


## Sum of sine partials at `phase` cycles of the fundamental.
static func _partials(harmonics: PackedFloat32Array, phase: float) -> float:
	var s := 0.0
	for k in harmonics.size():
		s += harmonics[k] * sin(TAU * fposmod(phase * (k + 1), 1.0))
	return s


static func _render_oneshot(
	recipe: SfxRecipe, mix_rate: int, rng: RandomNumberGenerator, out: PackedFloat32Array
) -> void:
	var frames := maxi(1, roundi(recipe.duration * mix_rate))
	out.resize(frames)
	var ratio := recipe.freq_end / recipe.freq_start
	var phase := 0.0
	var lowpassed := 0.0
	for i in frames:
		var t := float(i) / mix_rate
		var freq := recipe.freq_start * pow(ratio, t / recipe.duration)
		phase = fposmod(phase + freq / mix_rate, 1.0)
		var coeff := 1.0 - exp(-TAU * maxf(freq, MIN_CUTOFF_HZ) / mix_rate)
		lowpassed += coeff * (rng.randf_range(-1.0, 1.0) - lowpassed)
		var s := lerpf(_osc(recipe.wave, phase), lowpassed, recipe.noise_mix)
		out[i] = s * _envelope(t, recipe.duration, recipe.attack, recipe.release)


static func _envelope(t: float, duration: float, attack: float, release: float) -> float:
	var env := 1.0
	if attack > 0.0:
		env = minf(env, t / attack)
	if release > 0.0:
		env = minf(env, (duration - t) / release)
	return clampf(env, 0.0, 1.0)


static func _osc(wave: SfxRecipe.Wave, phase: float) -> float:
	match wave:
		SfxRecipe.Wave.TRIANGLE:
			return 4.0 * absf(phase - 0.5) - 1.0
		SfxRecipe.Wave.SAW:
			return 2.0 * phase - 1.0
		SfxRecipe.Wave.SQUARE:
			return 1.0 if phase < 0.5 else -1.0
		_:
			return sin(TAU * phase)


static func _normalise(samples: PackedFloat32Array, gain: float) -> void:
	var peak := 0.0
	for s in samples:
		peak = maxf(peak, absf(s))
	if peak <= 0.0:
		return
	var scale := minf(gain, 1.0) / peak
	for i in samples.size():
		samples[i] *= scale
