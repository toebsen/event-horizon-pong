class_name GameAudio
extends Node
## View-side sound: a mass-pitched drone per hole plus one-shots driven by `Events`.
## Every sound is synthesized once at startup into an `AudioStreamWAV` (no audio files,
## and not `AudioStreamGenerator`: non-threaded web exports only play prebaked streams).
## Never touches the simulation.

const MIX_RATE := 44100
const SEED := 1
const POOL_SIZE := 8

@export var config: AudioConfig

var _drones: Array[AudioStreamPlayer] = []
var _pool: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _chirp: AudioStreamWAV
var _spit: AudioStreamWAV
var _goal: AudioStreamWAV
var _whoosh: AudioStreamWAV
var _last_whoosh_ms: int = -1000000


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var drone := _render(config.drone, rng)
	_chirp = _render(config.chirp, rng)
	_spit = _render(config.spit, rng)
	_goal = _render(config.goal, rng)
	_whoosh = _render(config.whoosh, rng)
	for _i in 2:
		var player := AudioStreamPlayer.new()
		player.stream = drone
		player.volume_db = config.drone_volume_db
		add_child(player)
		player.play()
		_drones.append(player)
	for _i in POOL_SIZE:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_pool.append(voice)
	Events.comet_swallowed.connect(_on_swallowed)
	Events.comet_spat.connect(_on_spat)
	Events.goal_scored.connect(_on_goal)
	Events.wave_emitted.connect(_on_wave)


## Pitch_scale of a hole's drone: lighter holes ring higher (frequency ∝ 1/M).
static func drone_pitch(hole_pitch: float, mass: float, base_mass: float, exponent: float) -> float:
	return hole_pitch * pow(base_mass / maxf(mass, 0.001), exponent)


## Retunes both drones; call every frame with the current masses.
func set_masses(player_mass: float, opponent_mass: float, base_mass: float) -> void:
	_drones[0].pitch_scale = drone_pitch(
		config.player_drone_pitch, player_mass, base_mass, config.drone_mass_exponent
	)
	_drones[1].pitch_scale = drone_pitch(
		config.opponent_drone_pitch, opponent_mass, base_mass, config.drone_mass_exponent
	)


func _render(recipe: SfxRecipe, rng: RandomNumberGenerator) -> AudioStreamWAV:
	return Synth.to_stream(Synth.render_samples(recipe, MIX_RATE, rng), MIX_RATE, recipe.loop)


func _hole_pitch(hole_index: int) -> float:
	return config.player_drone_pitch if hole_index == GravitySim.PLAYER else config.opponent_drone_pitch


func _play(stream: AudioStreamWAV, volume_db: float, pitch: float = 1.0) -> void:
	var voice := _pool[_next_voice]
	_next_voice = (_next_voice + 1) % _pool.size()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.play()


func _on_swallowed(hole_index: int) -> void:
	_play(_chirp, config.chirp_volume_db, _hole_pitch(hole_index))


func _on_spat(hole_index: int) -> void:
	_play(_spit, config.spit_volume_db, _hole_pitch(hole_index))


func _on_goal(_scorer_index: int) -> void:
	_play(_goal, config.goal_volume_db)


func _on_wave(_position: Vector2, amplitude: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_whoosh_ms < int(config.whoosh_min_interval * 1000.0):
		return
	var level := clampf(amplitude / config.whoosh_reference_amplitude, 0.0, 1.0)
	if level <= 0.0:
		return
	_last_whoosh_ms = now
	_play(_whoosh, config.whoosh_volume_db + linear_to_db(level))
