class_name GameHaptics
extends Node
## Vibrates the device on gameplay events (`Events`) and on near passes of the comet by the
## player's hole. Respects `Settings.haptics_enabled`. Never touches the simulation.

@export var config: HapticsConfig

## Called as `vibrate.call(duration_ms, amplitude)`; tests swap in a recorder.
var vibrate: Callable = Input.vibrate_handheld

var _near_pass: NearPassDetector


func _ready() -> void:
	_near_pass = NearPassDetector.new(
		GravitySim.PLAYER, config.near_pass_capture_radii, config.near_pass_exit_factor
	)
	Events.comet_swallowed.connect(_on_swallowed)
	Events.comet_spat.connect(_on_spat)
	Events.goal_scored.connect(_on_goal_scored)
	Events.match_ended.connect(_on_match_ended)


## Call every frame with the live simulation (reads only).
func update_from(sim: GravitySim) -> void:
	if _near_pass.update(sim):
		_pulse(config.near_pass)


func _pulse(pulse: HapticPulse) -> void:
	if Settings.haptics_enabled and pulse != null:
		vibrate.call(pulse.duration_ms, pulse.amplitude)


func _on_swallowed(hole_index: int) -> void:
	if hole_index == GravitySim.PLAYER:
		_pulse(config.swallow)


func _on_spat(hole_index: int) -> void:
	if hole_index == GravitySim.PLAYER:
		_pulse(config.spit)


func _on_goal_scored(scorer_index: int) -> void:
	_pulse(config.goal_for if scorer_index == GravitySim.PLAYER else config.goal_against)


func _on_match_ended(winner_index: int) -> void:
	_pulse(config.match_won if winner_index == GravitySim.PLAYER else config.match_lost)
