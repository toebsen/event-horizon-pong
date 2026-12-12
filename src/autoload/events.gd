extends Node
## Global signal bus (autoload "Events"). Gameplay code emits here so UI,
## audio and haptics can react without references to the match scene.
## Only cross-cutting events belong here — keep local wiring local.

@warning_ignore("unused_signal")
signal match_started
@warning_ignore("unused_signal")
signal score_changed(score: PackedInt32Array)
@warning_ignore("unused_signal")
signal comet_swallowed(hole_index: int)
@warning_ignore("unused_signal")
signal comet_spat(hole_index: int)
@warning_ignore("unused_signal")
signal goal_scored(scorer_index: int)
@warning_ignore("unused_signal")
signal match_ended(winner_index: int)
@warning_ignore("unused_signal")
signal wave_emitted(position: Vector2, amplitude: float)
