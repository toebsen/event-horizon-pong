class_name MatchOptions
extends Resource
## What the match settings screen offers. Instance: `config/match_options.tres`.

## Selectable scores to win.
@export var points_choices: PackedInt32Array = PackedInt32Array([3, 5, 7, 11])
## Slowest and fastest speed of gravity (units/s) the "physics lab" slider allows. Keep `c_min`
## above the hole speeds (player 8) or the delayed-position solve loses accuracy, and high
## enough that field diagonal / c stays below `SimConfig.history_seconds`.
@export var c_min: float = 10.0
@export var c_max: float = 30.0
## Slider step (units/s).
@export var c_step: float = 1.0
