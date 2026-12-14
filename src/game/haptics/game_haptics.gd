class_name GameHaptics
extends Node
## Vibrates the device on gameplay events (`Events`) and on near passes of the comet by the
## holes the holder controls. Respects `Settings.haptics_enabled`. Never touches the simulation.

@export var config: HapticsConfig

## Called as `vibrate.call(duration_ms, amplitude)`; tests swap in a recorder.
var vibrate: Callable = Input.vibrate_handheld

## Holes whose plays the holder feels. Solo: the player's. Versus: both, on one shared phone.
var _felt_by := PackedInt32Array([GravitySim.PLAYER])
var _near_passes: Array[NearPassDetector] = []


func _ready() -> void:
	setup(_felt_by)
	Events.comet_swallowed.connect(_on_swallowed)
	Events.comet_spat.connect(_on_spat)
	Events.goal_scored.connect(_on_goal_scored)
	Events.match_ended.connect(_on_match_ended)


## Sets which holes the device holder controls; their plays are the ones felt.
func setup(felt_by: PackedInt32Array) -> void:
	_felt_by = felt_by
	_near_passes.clear()
	for hole_index in _felt_by:
		_near_passes.append(
			NearPassDetector.new(hole_index, config.near_pass_capture_radii, config.near_pass_exit_factor)
		)


## Call every frame with the live simulation (reads only).
func update_from(sim: GravitySim) -> void:
	for detector in _near_passes:
		if detector.update(sim):
			_pulse(config.near_pass)


func _pulse(pulse: HapticPulse) -> void:
	if Settings.haptics_enabled and pulse != null:
		vibrate.call(pulse.duration_ms, pulse.amplitude)


func _on_swallowed(hole_index: int) -> void:
	if hole_index in _felt_by:
		_pulse(config.swallow)


func _on_spat(hole_index: int) -> void:
	if hole_index in _felt_by:
		_pulse(config.spit)


func _on_goal_scored(scorer_index: int) -> void:
	_pulse(config.goal_for if scorer_index in _felt_by else config.goal_against)


func _on_match_ended(winner_index: int) -> void:
	_pulse(config.match_won if winner_index in _felt_by else config.match_lost)
