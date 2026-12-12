class_name GameAudio
extends Node
## View-side sound: a constant organ bed, a mass-pitched hum per hole, and one-shots driven
## by `Events`. The sounds are OGG files rendered offline by `tools/sounds.py` (`just sounds`).
## Never touches the simulation.

const POOL_SIZE := 8

@export var config: AudioConfig

var _drones: Array[AudioStreamPlayer] = []
var _pool: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _last_whoosh_ms: int = -1000000


func _ready() -> void:
	_add_loop(config.organ_bed, config.bed_volume_db)
	for _i in 2:
		_drones.append(_add_loop(config.hole_hum, config.hum_volume_db))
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


func _add_loop(stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	add_child(player)
	player.play()
	return player


func _hole_pitch(hole_index: int) -> float:
	return config.player_drone_pitch if hole_index == GravitySim.PLAYER else config.opponent_drone_pitch


func _play(stream: AudioStream, volume_db: float, pitch: float = 1.0) -> void:
	var voice := _pool[_next_voice]
	_next_voice = (_next_voice + 1) % _pool.size()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.play()


func _on_swallowed(hole_index: int) -> void:
	_play(config.chirp, config.chirp_volume_db, _hole_pitch(hole_index))


func _on_spat(hole_index: int) -> void:
	_play(config.spit, config.spit_volume_db, _hole_pitch(hole_index))


func _on_goal(_scorer_index: int) -> void:
	_play(config.goal, config.goal_volume_db)


func _on_wave(_position: Vector2, amplitude: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_whoosh_ms < int(config.whoosh_min_interval * 1000.0):
		return
	var level := clampf(amplitude / config.whoosh_reference_amplitude, 0.0, 1.0)
	if level <= 0.0:
		return
	_last_whoosh_ms = now
	_play(config.whoosh, config.whoosh_volume_db + linear_to_db(level))
